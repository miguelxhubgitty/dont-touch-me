extends RefCounted
## All pages use a centred 450 x 360 safe frame. No input reaches combat beneath them.
const M := preload("res://three/memory.gd")
const INK := Color("312b2b")
const PAPER := Color("fff8ea")
const GREEN := Color("266861")
const GOLD := Color("f1bd64")
const RED := Color("b54235")
const TITLES := ["Hands off!","Gotcha!","Return to sender","Cut short","Wrong side","Look over there!","Squeaked by","First victory"]
const TASKS := ["Deflect a live attack","Land a counter poke","Block an uppercut, then poke","Perfect the first cut of a combo","Beat his cheek prediction","Poke during a duck distraction","Win from nine apiece","Win a duel"]
var page := ""
var back := ""
var elapsed := 0.0
var latest := -1
var stamps: Array[int] = []
var revealed := 0
var selected := -1
var buttons := {}
var prize := ""
var mid_round := false
var preview := ""
var preview_time := 0.0

func earn(d,id: int):
	var m: Dictionary = d.record.data
	if m.feats & (1<<id): return
	m.feats |= 1<<id
	latest = id
	stamps.append(id)
	m.souvenir = id
	preview = TITLES[id]
	preview_time = d.clock+1.17

func show(d,name: String):
	page = name
	if name=="result": revealed = 0
	elapsed = 0
	buttons.clear()
	d.clear_pointer()
	d.hud.queue_redraw()

func offer(d,during: bool):
	mid_round = during
	back = "continue" if during else "result"
	show(d,"reward")
	d.cue("sign_settle",1.26)

func tick(d,dt: float):
	var old := elapsed
	if page=="result" and not d.record.data.calm and revealed<stamps.size() and elapsed>=revealed*0.45:
		d.cue("sign_settle",0.99+revealed*0.09)
		revealed += 1
	elapsed += dt
	if page=="reward" and old<0.54 and elapsed>=0.54: d.cue("tap_success",1.44)
	d.hud.queue_redraw()

func press(d,p: Vector2):
	var key := ""
	for k in buttons:
		if buttons[k].has_point(p): key = k
	if key=="":
		if page=="reward": elapsed = maxf(elapsed,1.08)
		if page=="result":
			elapsed = 4.5
			revealed = stamps.size()
		return
	var m: Dictionary = d.record.data
	match key:
		"continue":
			if m.news:
				m.news = false
				d.record.save()
			show(d,"")
			if mid_round:
				mid_round = false
				d.prepare()
				d.pose()
		"result","pause":
			if m.news:
				m.news = false
				d.record.save()
			show(d,"result" if key=="result" else "")
		"album":
			back = "pause" if d.paused else "result"
			selected = latest if latest>=0 else m.souvenir
			show(d,"album")
		"shop":
			back = "pause" if d.paused else "result"
			show(d,"shop")
		"play":
			show(d,"")
			d.press(d.screen/2)
		"rest": show(d,"")
		"calm":
			m.calm = not m.calm
			d.record.save()
		"retry":
			d.record.warning = ""
			d.record.save()
		M.TOY,M.LONGER,M.REBOUND:
			if d.record.unlock(key):
				prize = key
				show(d,"demo")
				d.cue("sign_settle")
		_:
			if key.is_valid_int():
				selected = int(key)
				if page=="album": elapsed = 0
				else: d.cue("tap_success")

func at(d,x,y) -> Vector2:
	return d.screen/2+Vector2(x,y)*d.unit

func button(d,key: String,text: String,x,y,w,active := false):
	var rect := Rect2(at(d,x-w/2,y-21),Vector2(w,42)*d.unit)
	buttons[key] = rect
	var style := StyleBoxFlat.new()
	style.bg_color = GREEN if active else Color("efdfc7")
	style.set_corner_radius_all(roundi(18*d.unit))
	d.hud.draw_style_box(style,rect)
	d.label(rect.get_center(),text,PAPER if active else INK,16)

func dare(m: Dictionary) -> String:
	for i in [0,1,2,3,5,7,4,6]:
		if i==5 and M.TOY not in m.skills: continue
		if not (m.feats & (1<<i)): return "Try · "+TASKS[i]
	return "All eight sketches earned!"

func draw(d):
	var m: Dictionary = d.record.data
	var points: int = d.record.points()
	var t := 1.35 if m.calm else elapsed
	buttons.clear()
	d.hud.draw_rect(Rect2(Vector2.ZERO,d.screen),PAPER)
	if page=="album":
		d.label(at(d,0,-149),"Rivalry scrapbook",INK,24)
		for i in 8:
			var loc := at(d,(i%4-1.5)*81,-91+int(i/4)*63)
			var rect := Rect2(loc-Vector2(36,28)*d.unit,Vector2(72,56)*d.unit)
			d.hud.draw_rect(rect,GOLD if selected==i else Color("f1e5d3"))
			if m.feats & (1<<i):
				buttons[str(i)] = rect
				icon(d,loc,i,0.72,t if i==selected else 0.0)
			else: d.label(loc,"?",INK,20)
		if selected in range(8) and m.feats & (1<<selected):
			icon(d,at(d,-135,51),selected,1.17,t)
			d.label(at(d,36,32),TITLES[selected],GREEN,20)
			d.label(at(d,36,60),TASKS[selected],INK,15)
		else: d.label(at(d,0,36),dare(m),GREEN,16)
		d.label(at(d,0,94),"Best streak  %d  ·  Blocks  %d  ·  Hits  %d" % [m.best,m.blocks,m.touches],INK,15)
		button(d,back,"Back",0,141,180,true)
	elif page=="result":
		var win: bool = d.tactics.you>=10
		d.label(at(d,0,-144),("You win!" if win else "He wins!")+"   %d – %d" % [d.tactics.you,d.tactics.blob],INK,27)
		if stamps.is_empty():
			icon(d,at(d,0,-74),7 if win else 0,1.35,t)
			d.label(at(d,0,-12),"Another round?" if win else "He looks pleased.",GREEN,19)
		else:
			draw_stamps(d,t)
		d.label(at(d,0,16),"Lifetime hits  %d  ·  %d to next point" % [m.touches,10-m.touches%10],INK,16)
		d.label(at(d,0,46),dare(m),GREEN,16)
		button(d,"album","Scrapbook",-85,91,162)
		button(d,"shop","Tricks · %d pts"%points,85,91,162)
		button(d,"rest","Let him rest",-85,143,162)
		button(d,"play","Rematch",85,143,162,true)
	else:
		var demo := page=="demo"
		var reveal := page=="reward"
		var heading := ("Wind-up Duck" if prize==M.TOY else prize) if demo else ("+1 skill point!" if reveal else "Your tricks")
		d.label(at(d,0,-144),heading,INK,27)
		var bounce := sin(PI*clampf((t-0.18)/0.36,0,1))
		var run := smoothstep(0.18,1.08,t)
		if demo:
			run = fmod(t,2.7)/2.7
			if prize==M.REBOUND: run = 1-absf(2*run-1)
			if prize==M.LONGER: run = fmod(t,3.6)/3.6
		if m.calm: run = 0.5
		var pos := at(d,lerpf(-135,90,run),-73-bounce*18)
		if reveal:
			var key := at(d,-72+126*run,-72-36*bounce)
			for side in [-1,1]:
				d.hud.draw_arc(key+Vector2(9*side,-18)*d.unit,9*d.unit,0,TAU,27,GOLD,4*d.unit,true)
			d.hud.draw_line(key,key-Vector2(0,18*d.unit),GOLD,6*d.unit,true)
			if t<1.08:
				for i in 9:
					var axis: Vector2 = Vector2.from_angle(i*TAU/9)*d.unit
					d.hud.draw_line(key+axis*36,key+axis*(36+18*bounce),GOLD,3*d.unit,true)
		icon(d,at(d,-54+27*bounce,-72),1,1.08,t)
		d.pastime.duck(d.hud,pos,d.unit*(1.26+bounce*0.27),t,demo and prize==M.REBOUND and fmod(t,2.7)>1.35)
		if demo:
			d.label(at(d,0,-9),"Use during wind-up or against a guard.",GREEN,18)
			d.label(at(d,0,24),"Poke while he follows the duck.",INK,16)
			if prize!=M.TOY:
				d.label(at(d,0,63),"He looks for 0.9 s longer." if prize==M.LONGER else "Even a kick sends the duck back.",GREEN,16)
			else:
				d.label(at(d,0,63),"If he’s watching, land a normal poke first.",RED,15)
			button(d,back,"Got it",0,126,216,true)
		else:
			d.label(at(d,0,-16),"Lifetime hits  %d   ·   %d %s available" % [m.touches,points,"point" if points==1 else "points"],GREEN,16)
			if reveal and t<0.54: return
			if M.TOY not in m.skills:
				d.label(at(d,0,18),"Interrupt a punch or a follow-up cut.",INK,16)
				if points: button(d,M.TOY,"Unlock Wind-up Duck · 1 pt",0,69,288,true)
				else: d.label(at(d,0,66),"%d more pokes to earn the duck" % (10-m.touches%10),INK,17)
			else:
				for i in 2:
					var item: String = [M.LONGER,M.REBOUND][i]
					var desc: String = ["Longer lure · +0.9 sec","Rebound · beat his kick"][i]
					var y := 23+i*49
					if points and item not in m.skills: button(d,item,desc+" · 1 pt",0,y,306,true)
					else: d.label(at(d,0,y),desc+(" · owned" if item in m.skills else " · 1 pt"),INK,16)
			button(d,back,"Later" if reveal else "Back",0,135,171)
	if d.record.warning!="": d.label(at(d,0,168),d.record.warning,RED,13)

func draw_stamps(d,t: float):
	var total := stamps.size()
	var spacing := minf(76,378.0/total)
	var visible_count := total if d.record.data.calm else mini(total,1+int(t/0.45))
	for i in visible_count:
		var age := t-i*0.45
		var kick := 0.0 if d.record.data.calm else sin(PI*smoothstep(0,0.27,age))
		var size := minf(1.08,spacing/69.0)*(1+0.27*kick)
		var pos := at(d,(i-(total-1)*0.5)*spacing,-78-9*kick)
		var tilt := 0.09 if i%2 else -0.09
		d.hud.draw_set_transform(pos,tilt,Vector2.ONE*d.unit*size)
		d.hud.draw_rect(Rect2(-30,-33,60,66),Color("f1dfbf"))
		d.hud.draw_rect(Rect2(-27,-30,54,60),RED if stamps[i]==7 else GREEN,false,1.8,true)
		d.hud.draw_set_transform(Vector2.ZERO)
		icon(d,pos,stamps[i],size*0.90,t)
		if visible_count==total:
			buttons[str(stamps[i])] = Rect2(pos-Vector2(0.5*spacing,36)*d.unit,Vector2(spacing,72)*d.unit)
	if selected in stamps and visible_count==total:
		d.label(at(d,0,-12),TASKS[selected],GREEN,17)
	else:
		d.label(at(d,0,-12),TITLES[stamps[visible_count-1]],GREEN,19)

func victory_sign(d):
	var u := 1.0 if d.record.data.calm else smoothstep(0,0.36,d.phase)*(1-smoothstep(1.26,1.62,d.phase))
	var pos: Vector2 = d.camera.unproject_position(d.rig.actor.to_global(Vector3(0,0.63,0.81)))
	pos.y += 63*(1-u)*d.unit
	var size: Vector2 = Vector2(162,39)*d.unit
	var rect := Rect2(pos-size/2,size)
	d.hud.draw_rect(rect,Color(GOLD,u))
	d.hud.draw_rect(rect,Color(INK,u),false,2*d.unit)
	d.label(pos,"DON’T TOUCH ME",Color(INK,u),15)

# Project souvenirs onto the resting actor. They never participate in picking.
func visit(d,id: int):
	var h: Node2D = d.hud
	var t: float = 1.0 if d.record.data.calm else d.phase
	var middle: Vector2 = d.camera.unproject_position(d.rig.actor.to_global(Vector3(0,1,0)))
	var height: float = middle.y-d.camera.unproject_position(d.rig.actor.to_global(Vector3(0,1.8,0))).y
	var s := height/42.0
	var beat := (sin(t*7.2)+1)*0.5
	h.draw_set_transform(middle,0,Vector2.ONE*s)
	if d.mode=="reading" and d.record.data.streak>=3:
		# A makeshift training headband after three consecutive losses.
		h.draw_line(Vector2(-30,-24),Vector2(30,-24),RED,8,true)
		h.draw_line(Vector2(27,-24),Vector2(45,-33+6*beat),RED,6,true)
		h.draw_line(Vector2(27,-24),Vector2(48,-18),RED,6,true)
		if id==7:
			h.draw_set_transform(Vector2.ZERO)
			return
	match id:
		0,1:
			var spot := Vector2(36-beat*9,3)
			h.draw_circle(spot,9,INK)
			h.draw_arc(spot,9,0,TAU,24,PAPER,1.5,true)
		2:
			var bag := Vector2(84+9*beat,18)
			h.draw_line(bag-Vector2(0,18),bag+Vector2(0,18),Color("c9a483"),36,true)
			h.draw_line(bag-Vector2(0,18),bag+Vector2(0,18),PAPER,31,true)
			var hand := Vector2(42,24).lerp(bag-Vector2(18,18),beat)
			h.draw_circle(hand,15,RED)
			h.draw_circle(hand-Vector2(9,-6),6,RED)
		3,4:
			h.draw_set_transform(middle+Vector2(-63,27)*s,PI*beat if id==4 else -0.36,Vector2.ONE*s)
			h.draw_rect(Rect2(-18,-24,36,48),GOLD)
			for i in [-9,0,9]:
				h.draw_line(Vector2(-12,i),Vector2(12,i),INK,2)
			h.draw_line(Vector2(-14,18),Vector2(14,-18*beat),RED,4)
		5:
			d.pastime.duck(h,middle+Vector2(-69,36)*s,s,t,true)
		6:
			var lens := Vector2(12+9*beat,-12)
			h.draw_arc(lens,16,0,TAU,36,GOLD,3,true)
			h.draw_line(lens+Vector2(12,12),lens+Vector2(30,30),GOLD,6)
		7:
			h.draw_set_transform(middle+Vector2(0,-39)*s,-0.18+0.09*beat,Vector2.ONE*s)
			h.draw_colored_polygon(PackedVector2Array([Vector2(-19,3),Vector2(-24,-18),Vector2(-9,-9),Vector2(0,-24),Vector2(9,-9),Vector2(24,-18),Vector2(19,3)]),GOLD)
	h.draw_set_transform(Vector2.ZERO)

func icon(d,pos: Vector2,id: int,scale_factor: float,t: float):
	var h: Node2D = d.hud
	var k := sin(t*6)*0.5+0.5
	h.draw_set_transform(pos,0,Vector2.ONE*scale_factor*d.unit)
	var outline := PackedVector2Array()
	for i in 37:
		var a := PI*i/36
		outline.append(Vector2(cos(a)*22,12-sin(a)*30))
	for i in 19:
		var a := PI*i/18
		outline.append(Vector2(-cos(a)*22,12+sin(a)*7))
	h.draw_colored_polygon(outline,INK)
	for side in [-1,1]:
		h.draw_circle(Vector2(side*7+3*k,1),3,PAPER)
	match id:
		0,1,2:
			var spot := Vector2(24-k*9,10-k*(24 if id==2 else 0))
			if id==0: spot = Vector2(-21,-9+9*k)
			if id==1:
				for i in [-1,0,1]:
					h.draw_line(Vector2(21,3),Vector2(24+i*6,-6),GOLD,1.8,true)
			h.draw_circle(spot,10,RED if id!=1 else GOLD)
			h.draw_circle(spot-Vector2(3,3),2,PAPER)
		3,4:
			h.draw_set_transform(pos-Vector2(18,12)*d.unit*scale_factor,(k*PI if id==4 else -0.27),Vector2.ONE*scale_factor*d.unit)
			h.draw_rect(Rect2(-12,-15,24,30),GOLD)
			for i in [-6,0,6]: h.draw_line(Vector2(-8,i),Vector2(8,i),INK,2)
			h.draw_line(Vector2(-9,12),Vector2(9,-12*k),RED,3)
		5:
			d.pastime.duck(h,pos+Vector2(12+18*k,9)*d.unit*scale_factor,0.63*d.unit*scale_factor,t)
		6:
			var lens := Vector2(6+9*k,0)
			h.draw_arc(lens,10,0,TAU,36,GOLD,3,true)
			h.draw_line(lens+Vector2(7,7),lens+Vector2(18,18),GOLD,5)
		7:
			h.draw_colored_polygon(PackedVector2Array([Vector2(-15,-12),Vector2(-19,-27),Vector2(-7,-21),Vector2(0,-30-4*k),Vector2(7,-21),Vector2(19,-27),Vector2(15,-12)]),GOLD)
	h.draw_set_transform(Vector2.ZERO)
