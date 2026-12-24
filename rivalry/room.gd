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
		audio[cue] = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://"+cue+".wav"))
	voice.volume_db = -9
	if checking:
		save_prefix = "res://test-round-"
		verify.call_deferred()
	elif "--fresh" in OS.get_cmdline_user_args():
		save_prefix = ""
		quiet()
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
	if not checking and what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and playing():
		tree_open = false
		settings = true

func cue(key,pitch=1.0):
	if not memory.muted:
		voice.stream = audio[key]
		voice.pitch_scale = pitch
		voice.play()

func state(next):
	mode = next
	rival.on_state(self)
	phase = 0

func quiet(choice=-1):
	you = 0
	blob = 0
	turn = 0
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
		"shield": return (p.x-pos.x)*side>=-4
		"field": return true
		"parry": return fmod(phase/pace(),1.17)<0.63
		"gap": return abs(p.x-gap())>25
	return false

func score(player):
	guard = ""
	if player:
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
			if phase>=0.81*pace():
				state("attack")
				cue("slide")
		"attack":
			if progress()>=1: score(false)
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
	rival.perform(self,dt,pos.x-before)

func _input(event):
	if event is InputEventMouseButton and event.button_index==1 and event.pressed:
		press((event.position-center)/scale_ui)

func playing():
	return mode in ["guard","windup","attack","hit","boast","counter","toy"]

func press(p):
	if settings:
		if abs(p.x-225)<129 and abs(p.y-180)<66:
			if p.y<180:
				memory.muted = not memory.muted
				voice.stop()
			else: memory.slow = not memory.slow
			save()
		else: settings = false
		return
	if tree_open:
		buy(p)
		return
	impact = p
	if mode in ["quiet","waking"]:
		if rival.contains_touch(center+p*scale_ui):
			state("provoked")
			cue("tap_success")
		return
	if not playing(): return
	if p.distance_to(Vector2(410,43))<27:
		settings = true
		return
	if abs(p.y-97)<23:
		if abs(p.x-146)<70: tree_open = true
		elif abs(p.x-304)<70 and mode=="guard" and cooldown<=0 and not memory.skills.is_empty():
			lure_time = ((1.08 if memory.get("tricked",false) else 1.89)+(0.9 if "Longer lure" in memory.skills else 0))*pace()
			rebound = "Rebound" in memory.skills
			guard = ""
			cooldown = 8.1
			state("toy")
			cue("slide")
		return
	if mode=="attack":
		if p.distance_to(target())<=radius()+9 or (attack==2 and rival.contains_touch(center+p*scale_ui)):
			memory.blocks += 1
			state("counter")
			cue("jump_land")
		return
	if mode not in ["counter","guard","toy"]: return
	if guard=="field" and p.distance_to(pos+Vector2(0,-78))<32:
		guard = ""
		cue("box_lower")
		return
	if not rival.contains_touch(center+p*scale_ui): return
	if protected(p):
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
		box(Vector2(225,180),Vector2(270,144),PAPER,24)
		label(Vector2(225,153),"Sound off" if memory.muted else "Sound on")
		label(Vector2(225,221),"Slower play" if memory.slow else "Normal speed")
		words(Vector2(225,292),"Tap outside to resume",17,INK)
		return
	words(Vector2(225,38),"FIRST TO 10",14,MINT)
	words(Vector2(225,66),"You   %d     /     %d   Blob" % [you,blob],24,INK)
	for i in [-1,0,1]:
		draw_circle(Vector2(410+i*8,43),2.7,INK)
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
		"counter": hint = "Blocked! Tap him!"
		"toy":
			draw_circle(pos+Vector2(-72,18-abs(sin(phase*10))*36),18,GOLD)
			hint = "Distracted!"
		"hit": hint = "Skill point earned!" if memory.touches%10==0 else ["Hey!","Oh, come on!","Seriously?"][you%3]
		"boast": hint = ["Too slow!","My point!","Had enough?"][blob%3]
		"guard":
			hint = "Tap him!"
			if guard=="shield":
				var at = pos+Vector2(side*35,0)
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

func verify():
	get_tree().create_timer(25).timeout.connect(func(): get_tree().quit(1))
	assert(get_node_or_null("/root/SaveStore")==null)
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
	voice.stop()
	voice.stream = null
	await get_tree().create_timer(0.3).timeout
	print("Duel PASS: six pastimes, interrupts, blocks, both outcomes and reload")
	get_tree().quit()
