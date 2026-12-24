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
const LIMIT = 7
var jam = 0.0
var memory = {"round_blocks":0,"result":"","victories":0,"losses":0,"streak":0,"best":0,"rushes":0,"touches":0,"blocks":0,"skills":[],"side":-1,"stage":0,"wins":[],"laps":0,"real":1,"removed":[],"pokes":0,"muted":false,"slow":false,"away":0,"mod":""}
const NAMES = ["First contact","Quick feet","Under cover","Barricade","Double take",
	"Shield","Force field","Parry","Sliding guard","Last stand"]
const HINTS = ["Tap him. Catch him when he lands.","Catch the landing or wait for a taunt.",
	"Lift the pot or catch a peek.","Pull the boards or ring the pot.","Find the one that breathes.",
	"Tap past the shield.","Break the glowing relays in order.","Strike when the ring opens.",
	"Tap through the moving gap.","Break the field, then flank him."]
const RELAYS = [Vector2(87,252),Vector2(363,252)]
const SKILLS = ["Wind-up toy","Longer lure","Rebound"]
const MINT = Color("387569")
const GOLD = Color("ffca68")
var tree_open = false
var guard = -1
var relay = 0
var wave = 0.0
var cooldown = 0.0
var rebound = 0.0
var bouncing = false
var lure_time = 0.0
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
		audio[cue] = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://"+cue+".wav"))
	voice.volume_db = -9
	if checking:
		save_prefix = "res://test-round-"
		verify.call_deferred()
	elif "--fresh" in OS.get_cmdline_user_args():
		save_prefix = ""
		reset_room()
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
	var away = Time.get_unix_time_from_system()-memory.away
	if generation and away >= 300 and memory.removed.is_empty():
		adapt(away)
	reset_room()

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
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		drag = -1
		offset = Vector2.ZERO
		if is_node_ready():
			save()

func adapt(away):
	if memory.stage>=5:
		memory.mod = "counter" if memory.wins.has("flank") or memory.wins.has("relay") else ""
		return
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

func finish(result):
	memory.result = result
	if result=="won":
		memory.victories += 1
		memory.streak += 1
		memory.best = maxi(memory.best,memory.streak)
	else:
		memory.losses += 1
		memory.streak = 0
	rebound = 0

func rematch():
	memory.result = ""
	memory.round_blocks = 0
	memory.stage = 0
	memory.pokes = 0
	memory.removed = []
	memory.mod = ""
	jam = 0
	cooldown = 0
	adapt(0)
	reset_room()

func reset_room():
	if memory.result!="":
		pos = HOME
		state("result")
		rival.perform(self,0,0)
		return
	guard = memory.side if memory.mod=="counter" else -1
	relay = 1 if memory.wins.has("relay") else 0
	wave = 0
	rebound = 0
	distracted = 0
	misses = 0
	knocks = 0
	pos = HOME
	if memory.stage==0 and memory.mod in ["left","right"]:
		pos.x += 72 if memory.mod=="right" else -72
	if memory.stage==4:
		pos.x = SLOTS[memory.real]
	rival.perform(self,0,0)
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
	rival.on_state(self)
	phase = 0

func win(tactic):
	contact()
	if memory.stage in [5,9]:
		memory.side = 1 if impact.x>pos.x else -1
	state("caught")
	cue("tap_success",0.86)
	memory.wins.append(tactic)
	if memory.wins.size()>18:
		memory.wins.pop_front()
	memory.stage = (memory.stage+1)%NAMES.size()
	if memory.stage==0:
		memory.laps += 1
		finish("won")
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
	if not checking and not settings and not tree_open:
		step(minf(dt,0.09))
	queue_redraw()

func step(dt):
	var previous_x = pos.x
	clock += dt
	jam = maxf(0,jam-dt)
	cooldown = maxf(0,cooldown-dt)
	if mode in ["idle","blocked"]:
		wave += dt/(1.6 if memory.slow else 1.0)
	if rebound>0:
		rebound -= dt
		if rebound<=0 and mode in ["idle","blocked","exposed"]:
			lure(0.9,true)
	distracted = maxf(0,distracted-dt)
	if memory.stage==3 and mode=="idle":
		pos.x = move_toward(pos.x,54 if distracted>0 else 225,450*dt)
	phase += dt
	flash -= dt
	var pace = 1.6 if memory.slow else 1.0
	if memory.result!="" and mode!="result" and mode!="caught" and phase>=0.45:
		state("result")
		cue("sign_settle",1.2 if memory.result=="won" else 0.81)
	match mode:
		"result":
			pass
		"windup":
			if phase>=0.81*pace:
				state("sweep")
				cue("slide")
		"sweep":
			if phase>=0.36*pace:
				state("off_balance")
		"off_balance":
			if phase>=1.08*pace:
				state("idle")
		"caught":
			if phase>0.36:
				state("notebook" if memory.stage==0 else "sulk")
				cue("squish",0.75)
		"sulk","notebook":
			if phase>(2.25 if mode=="notebook" else 0.81):
				reset_room()
		"toy":
			if phase>=lure_time:
				state("exposed" if (memory.stage==2 and 3 in memory.removed) or (memory.stage==3 and 2 in memory.removed) else "idle")
				if "Rebound" in memory.skills and not bouncing:
					rebound = 0.54
		"poke","slap","blocked":
			if phase>0.36 and memory.result=="":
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
			if memory.stage in [1,5,7,8,9] and not field_up() and phase>(1.8 if memory.rushes>=2 else 3.6) and rebound<=0:
				state("windup")
				cue("box_raise")
			elif memory.stage==1 and phase>2.7 and memory.mod!="guard" and memory.rushes<2:
				state("taunt")
			if memory.stage==2 and phase>(6.3 if memory.mod=="peek" else 4.5):
				state("peek")
		"taunt","peek":
			if phase>1.35*pace:
				state("windup" if mode=="taunt" and memory.stage==1 else "idle")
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

	var walk = pos.x-previous_x if memory.stage==3 and mode=="idle" else 0
	rival.perform(self,dt,walk)

func _input(event):
	if event is InputEventMouseButton and event.button_index==1:
		if not tree_open and event.pressed and event.position.distance_to(Vector2(get_viewport_rect().size.x-32,32))<27:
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
		if memory.result!="":
			if event.pressed:
				press(p)
			return
		if tree_open:
			if event.pressed:
				buy(p)
			return
		if event.pressed:
			if abs(p.y-101)<23 and abs(p.x-146)<70:
				tree_open = true
				drag = -1
				offset = Vector2.ZERO
			elif abs(p.y-101)<23 and abs(p.x-304)<70:
				cast()
			else:
				press(p)
		else:
			release_prop(p)
	elif event is InputEventMouseMotion and drag>=0:
		offset = (event.position-center)/scale_ui-origin

func press(p):
	if memory.result!="":
		if mode=="result" and phase>=0.36 and abs(p.x-225)<96 and abs(p.y-345)<24:
			rematch()
		return
	if mode in ["caught","sulk","notebook","collapse","blocked"] or drag>=0:
		return
	impact = p
	flash = 0.27
	var hit = rival.contains_touch(center+p*scale_ui)
	if mode in ["windup","sweep"]:
		if hit:
			swat()
		return
	if mode=="off_balance":
		if hit:
			memory.rushes = maxi(0,memory.rushes-1)
			win("counter")
		return
	if mode=="toy":
		if hit:
			win("toy")
		return
	match memory.stage:
		0,1:
			if mode=="coil" and memory.stage==1:
				swat()
			elif mode in ["coil","hop","slap"]:
				cue("tap_miss")
			elif hit and memory.stage==0 and memory.pokes<4:
				memory.pokes += 1
				contact()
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
						if not hit:
							return
						win("observe" if memory.removed.is_empty() else "rush")
					else:
						score_block()
						memory.removed.append(i)
						state("taunt")
						cue("squish")
						save()
					return

		5,6,7,8,9:
			defend(p,hit)

func contact():
	memory.touches += 1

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

func toy_ready():
	return jam<=0 and memory.result=="" and (memory.stage!=0 or memory.pokes>=4) and not memory.skills.is_empty() and cooldown<=0 and drag<0 and mode in ["idle","taunt","open","peek","exposed"]

func cast():
	if not toy_ready():
		return
	cooldown = 8.1
	lure((1.08 if memory.wins.slice(-3).has("toy") else 2.16)+(0.9 if "Longer lure" in memory.skills else 0.0))

func lure(seconds,second=false):
	bouncing = second
	lure_time = seconds*(1.6 if memory.slow else 1.0)
	state("toy")
	cue("slide")

func field_up():
	return memory.stage in [6,9] and memory.removed.size()<2

func next_relay():
	return (relay+memory.removed.size())%2

func parrying():
	return fmod(wave,2.16)<(1.35 if memory.wins.has("timing") else 1.08)

func gap():
	return 225+sin(wave*(2.7 if memory.wins.has("gap") else 1.8))*81

func score_block():
	memory.blocks += 1
	memory.round_blocks += 1
	if memory.round_blocks==LIMIT:
		finish("lost")

func swat():
	memory.rushes = mini(3,memory.rushes+1)
	jam = 2.7
	rebound = 0
	score_block()
	state("slap")
	cue("squish")
	save()

func block():
	score_block()
	state("blocked")
	cue("squish")
	save()

func defend(p,hit):
	if field_up():
		for i in 2:
			if p.distance_to(RELAYS[i])<33 and i not in memory.removed:
				if i==next_relay():
					memory.removed.append(i)
					cue("box_lower")
					save()
				else:
					block()
				return
		if p.distance_to(pos)<88:
			block()
		return
	if not hit:
		return
	match memory.stage:
		5,9:
			if (p.x-pos.x)*guard>=-5:
				guard *= -1
				block()
			else:
				win("flank")
		6: win("relay")
		7:
			if parrying():
				block()
			else:
				win("timing")
		8:
			if abs(p.x-gap())<=27:
				win("gap")
			else:
				block()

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
			block()
			knocks += 1
			if knocks>=3 and memory.result=="":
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

func decoy(at,i):
	var lean = sin(clock*2)*3 if memory.mod=="swap" else 0
	var blink = (i==0 or memory.mod=="blink") and fmod(clock,1.8)<0.12
	oval(at+Vector2(0,47),Vector2(47,6),Color(0,0,0,0.1))
	draw_texture_rect(preload("res://assets/blob/body.png"),Rect2(at+Vector2(-60+lean,-43),Vector2(120,87)),false)
	for side in [-1,1]:
		oval(at+Vector2(lean+side*15,-3),Vector2(6,1 if blink else 9),PAPER)
	if i!=0:
		draw_line(at+Vector2(25,28),at+Vector2(34,17),WOOD,2)

func pot(p):
	box(p+Vector2(82,-9),Vector2(54,16),WOOD,7)
	box(p,Vector2(148,106),STEEL,22)
	box(p+Vector2(0,47),Vector2(158,16),Color("ccd6db"),7)
	draw_line(p+Vector2(-51,-31),p+Vector2(-51,26),PAPER,6,true)
	draw_line(p+Vector2(-37,-34),p+Vector2(-37,-12),PAPER,3,true)

func layout():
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

func _draw():
	var screen = get_viewport_rect().size
	if mode in ["slap","sweep","windup"]:
		# Sweep past the finger even on a dead-centre tap.
		var side = 1 if impact.x>=pos.x else -1
		var u = minf(1,phase/(0.576 if mode=="sweep" and memory.slow else 0.36))
		var palm = pos+Vector2(side*73*sin(TAU*u),-54*sin(PI*u))
		if mode=="sweep":
			palm = pos+Vector2(side*68*cos(PI*u),-48+33*sin(PI*u))
		if mode=="windup":
			palm = pos+Vector2(side*68,-48+sin(phase*18)*3)
		var hand = center+palm*scale_ui
		draw_line(center+(pos+Vector2(0,12))*scale_ui,hand,Color("202124"),15*scale_ui,true)
		oval(hand,Vector2(17,12)*scale_ui,Color("202124"))
	for i in [-1,0,1]:
		draw_circle(Vector2(screen.x-32+i*8,32),2.5,INK)
	draw_set_transform(center,0,Vector2.ONE*scale_ui)
	if mode in ["windup","sweep","off_balance","result","slap"]:
		if mode=="result":
			draw_result()
		elif mode=="off_balance":
			for i in 3:
				draw_circle(pos+Vector2(sin(clock*6+i*TAU/3)*36,-65+i*4),5,GOLD)
		elif mode=="windup":
			words(pos+Vector2(0,-70),"!",36,RED)
	elif mode in ["caught","sulk","notebook"]:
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
	elif mode=="toy":
		var ball = Vector2(95 if pos.x>150 else 355,289-abs(sin(phase*10))*45)
		draw_circle(ball,19,INK)
		draw_circle(ball,16,GOLD)
		draw_arc(ball,12,PI,PI*1.5,12,PAPER,4,true)
		draw_arc(pos,72,-PI/2,TAU*(1-phase/lure_time)-PI/2,54,MINT,4,true)
	elif memory.stage>=5:
		draw_defence()
	elif memory.stage==4:
		for i in 3:
			var at = Vector2(SLOTS[i],260)
			if i in memory.removed:
				oval(at+Vector2(0,45),Vector2(54,7),INK)
			elif i!=memory.real:
				decoy(at,i)
	else:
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
	if mode!="result":
		draw_score()
	if settings:
		box(Vector2(225,180),Vector2(270,144),PAPER,24)
		label(Vector2(225,153),"Sound off" if memory.muted else "Sound on")
		label(Vector2(225,221),"Slower play" if memory.slow else "Normal speed")
	if status:
		label(Vector2(225,90),status)

func clear_field():
	press(RELAYS[1-next_relay()])
	assert(mode=="blocked")
	step(0.45)
	press(RELAYS[next_relay()])
	press(RELAYS[next_relay()])
	assert(not field_up())

func snapshot(tag):
	if DisplayServer.get_name()!="headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://duel-"+tag+".png")

func verify():
	get_tree().create_timer(12).timeout.connect(func(): get_tree().quit(1))
	reset_room()
	assert(get_node_or_null("/root/SaveStore")==null)
	assert(get_node_or_null("/root/Customization")==null)
	assert(rival.idle_outline.size()==80)
	for round_id in 2:
		rival.use_adobe_idle = round_id==0
		rival.use_adobe_reactions = round_id==0
		for stage in NAMES.size():
			assert(memory.stage==stage)
			step(0.36)
			assert(rival.uses_authored_visual()==(round_id==0))
			assert(not rival.contains_touch(center+Vector2(10,10)*scale_ui))
			await get_tree().process_frame
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://view%d-%d.png"%[round_id,stage])
			match stage:
				0,1:
					if stage==0:
						for i in 4:
							press(pos)
							assert(rival.reaction==rival.POKES[i])
							if round_id==0:
								assert(rival.player.current_animation==rival.AUTHORED_REACTIONS[rival.reaction])
							step(0.4)
					press(pos)
					assert(mode=="coil")
					step(0.4)
					step(0.21)
					assert(mode=="hop")
					assert(rival.contains_touch(center+pos*scale_ui))
					step(0.59)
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
					press(HOME)
					assert(mode=="idle" and drag==1)
					release_prop(HOME)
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
				5,9:
					if stage==9:
						clear_field()
					press(pos+Vector2(guard*25,0))
					assert(mode=="blocked")
					step(0.45)
					press(pos-Vector2(guard*25,0))
				6:
					clear_field()
					press(pos)
				7:
					press(pos)
					assert(mode=="blocked")
					step(1.17)
					press(pos)
				8:
					while abs(gap()-225)>20:
						step(0.09)
					press(pos)
			assert(mode=="caught")
			assert(memory.blocks==round_id*6+[0,0,0,0,1,2,3,4,4,6][stage])
			assert(memory.touches==round_id*14+stage+5)
			assert(rival.reaction==rival.CAUGHT[stage])
			step(0.54)
			step(3)
		assert(mode=="result" and memory.result=="won" and memory.streak==round_id+1)
		step(0.54)
		await snapshot("won")
		press(Vector2(225,345))
		assert(memory.round_blocks==0 and mode=="idle")
	assert(memory.laps==2)
	memory.laps = -1
	generation = 0
	restore()
	assert(memory.laps==2 and memory.wins.size()==18 and memory.touches==28 and memory.blocks==12)
	tree_open = true
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://viewskills.png")
	buy(skill_at(0))
	buy(skill_at(1))
	assert(points()==0)
	memory.skills = []
	generation = 0
	restore()
	assert(memory.skills==["Wind-up toy","Longer lure"])
	cast()
	assert(mode=="idle")
	memory.stage = 1
	reset_room()
	cast()
	assert(mode=="toy" and lure_time>3)
	press(pos)
	assert(memory.touches==29)
	step(0.54)
	step(3)
	cast()
	assert(mode!="toy")
	step(6)
	cast()
	assert(mode=="toy" and lure_time<2)
	memory.skills.append("Rebound")
	memory.slow = true
	step(4)
	step(0.6)
	assert(mode=="toy" and bouncing)
	step(2)
	step(1)
	assert(mode!="toy")
	memory.slow = false
	memory.stage = 2
	memory.wins = ["lift","lift","lift"]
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
	step(0.54)
	step(3)
	memory.stage = 0
	reset_room()
	for frame in 600:
		step(1.0/30)
	assert(not rival.asleep)
	memory.stage = 5
	reset_room()
	step(4)
	assert(mode=="windup" and not toy_ready())
	await snapshot("bait")
	press(pos)
	assert(mode=="slap" and jam>0)
	await snapshot("swat")
	step(0.54)
	cast()
	assert(mode=="idle")
	step(4)
	step(0.9)
	assert(mode=="sweep")
	step(0.45)
	assert(mode=="off_balance")
	press(pos)
	assert(mode=="caught" and memory.stage==6)
	step(0.54)
	step(1)
	for remaining in range(LIMIT-memory.round_blocks):
		press(pos)
		assert(mode=="blocked")
		step(0.54)
	assert(mode=="result" and memory.losses==1 and memory.best==2 and memory.streak==0)
	step(0.45)
	await snapshot("lost")
	press(pos)
	assert(memory.round_blocks==LIMIT)
	generation = 0
	restore()
	assert(mode=="result" and memory.losses==1)
	step(0.45)
	press(Vector2(225,345))
	assert(memory.stage==0 and memory.skills.size()==3 and memory.round_blocks==0)
	voice.stop()
	voice.stream = null
	await get_tree().create_timer(0.3).timeout
	print("Rivalry PASS: ten encounters, both poses, swat, jam, win, loss, reload and rematch")
	get_tree().quit()

func draw_defence():
	var tint = RED if mode=="blocked" else MINT
	if field_up():
		draw_circle(pos,87,Color(0.22,0.62,0.62,0.19))
		for radius in [81,87]:
			draw_arc(pos,radius,0,TAU,72,tint,3,true)
		for i in 2:
			var at = RELAYS[i]
			if i in memory.removed:
				draw_circle(at,8,STEEL)
				continue
			var active = i==next_relay()
			draw_line(at,pos.lerp(at,0.64),tint,5)
			if active:
				draw_arc(at,29+sin(clock*6)*3,0,TAU,36,WOOD,3,true)
			draw_circle(at,24,INK)
			draw_circle(at,21,GOLD if active else STEEL)
			label(at+Vector2(0,6),str(1 if i==relay else 2))
	elif memory.stage in [5,9]:
		var at = pos+Vector2(guard*35,0)
		var rim = PackedVector2Array()
		for point in [Vector2(-40,-45),Vector2(0,-58),Vector2(40,-45),Vector2(36,19),Vector2(0,54),Vector2(-36,19),Vector2(-40,-45)]:
			rim.append(at+point)
		draw_colored_polygon(rim,tint)
		draw_polyline(rim,INK,4,true)
		draw_circle(at,17,INK)
		draw_circle(at,14,GOLD)
		draw_arc(at,10,PI,1.5*PI,9,PAPER,3,true)
	elif memory.stage==7:
		if parrying():
			draw_circle(pos,73,Color(0.8,0.2,0.1,0.16))
			draw_arc(pos,73,0,TAU,54,RED,6,true)
			for i in 8:
				var axis = Vector2.UP.rotated(i*PI/4+wave)
				draw_line(pos+axis*67,pos+axis*83,INK,4,true)
		else:
			for side in [0,PI]:
				draw_arc(pos,85,side-0.54,side+0.54,18,MINT,5,true)
	elif memory.stage==8:
		for side in [-1,1]:
			var edge = gap()+27*side
			var end = 225+side*144
			box(Vector2((edge+end)/2,260),Vector2(abs(end-edge),112),STEEL,6)
			draw_line(Vector2(edge+side*6,219),Vector2(edge+side*6,301),tint,4,true)

func words(at,value,size,color):
	draw_string(ThemeDB.fallback_font,at-Vector2(215,0),value,HORIZONTAL_ALIGNMENT_CENTER,430,size,color)

func draw_result():
	var won = memory.result=="won"
	words(Vector2(225,44),"You win!" if won else "Blob wins!",32,MINT if won else RED)
	words(Vector2(225,77),"%d cleared    /    %d blocked" % [10 if won else memory.stage,memory.round_blocks],19,INK)
	words(Vector2(225,107),"Wins %d    Losses %d    Streak %d    Best %d" % [memory.victories,memory.losses,memory.streak,memory.best],16,INK)
	box(Vector2(225,156),Vector2(234,46),PAPER)
	var boast = ["Didn't even flinch.","Try the other side.","Saw that coming."][memory.losses%3]
	if memory.rushes>=2:
		boast = "Always in a hurry."
	if won:
		boast = "I let you win." if memory.streak==1 else "Again?!"
		if memory.round_blocks==LIMIT-1:
			boast = "One more block..."
	words(Vector2(225,162),boast,18,INK)
	box(Vector2(225,345),Vector2(192,46),MINT)
	words(Vector2(225,352),"Rematch",20,PAPER)

func draw_score():
	if tree_open:
		draw_skills()
		return
	var stage = memory.stage
	words(Vector2(225,35),"%02d / 10    %s" % [stage+1,NAMES[stage]],17,MINT)
	var cleared = 10 if memory.result=="won" else memory.stage
	words(Vector2(225,69),"You  %d/10     Blob  %d/%d" % [cleared,memory.round_blocks,LIMIT],23,INK)
	box(Vector2(146,101),Vector2(140,40),GOLD if points()>0 else PAPER)
	words(Vector2(146,107),"Skills  ·  %d" % points(),17,INK)
	var ready = toy_ready()
	box(Vector2(304,101),Vector2(140,40),MINT if ready else PAPER)
	var action = "Throw toy" if ready else "Toy  %ds" % ceili(cooldown)
	if memory.skills.is_empty():
		action = "%d / 10 taps" % (memory.touches%10)
	elif not ready and cooldown<=0:
		action = "Toy resting"
	if jam>0 and not memory.skills.is_empty():
		action = "Jammed %ds" % ceili(jam)
	words(Vector2(304,107),action,16,PAPER if ready else INK)
	var hint = HINTS[stage]
	if stage==0 and memory.pokes>=4:
		hint = "Catch him after the dodge."
	if stage==9 and not field_up():
		hint = HINTS[5]
	if stage==7 and not parrying():
		hint = "Now!"
	if mode in ["caught","sulk","notebook","poke"]:
		hint = "+1   •   Skill point earned!" if memory.touches%10==0 else "+1   •   Got him!"
	elif mode in ["blocked","slap"] or (stage==4 and mode=="taunt"):
		hint = "Blocked!   +1 for Blob"
	elif mode=="toy":
		hint = "He knows this trick. Quick!" if memory.wins.slice(-3).has("toy") else "He's distracted. Tap him!"
	if mode in ["windup","sweep","off_balance","slap"]:
		hint = {"windup":"Wait for the swat!","sweep":"Duck!","off_balance":"Now! Tap him!","slap":"Too slow!"}[mode]
	elif mode=="blocked":
		hint = ["Nice try.","Again?","Predictable.","My point!"][memory.round_blocks%4]
	elif mode=="sulk":
		hint = ["Lucky shot.","How did you...","Oh, come on!"][memory.stage%3]
	elif mode=="notebook":
		hint = "Ten down!"
	elif mode=="idle" and memory.stage==0 and memory.pokes==0:
		hint = "Clear 10 before he blocks 7."
	words(Vector2(225,371),hint,18,INK)

func draw_skills():
	box(Vector2(225,184),Vector2(422,311),PAPER,22)
	words(Vector2(225,65),"Skills    •    %d available" % points(),22,INK)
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
