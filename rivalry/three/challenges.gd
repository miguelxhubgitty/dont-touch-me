extends RefCounted
## Everything earned here is cosmetic. The score and skill economy stay independent.
const TASKS := ["Win without the duck","Bat back three balloons","Win from five points down","Win with only perfect sword blocks","Win five matches in a row","Use Rebound after his kick, then poke"]
const REWARDS := ["Jade blade","Surf bat","Ice gloves","Gold burst","Champ scarf","Juggling"]
const DAILY := ["Land five pokes","Block four attacks","Return a balloon","Perfect a parry","Win a match"]
const TARGETS := [5,4,1,1,1]
var used_duck := false
var behind := 0
var steel := 0
var flawless := true
var won := []
var selected := 0
var daily_done := false

func begin(m: Dictionary):
	used_duck = false
	behind = 0
	steel = 0
	flawless = true
	won.clear()
	daily_done = false
	roll(m)

func roll(m: Dictionary):
	var today := Time.get_date_string_from_system()
	if today<=str(m.daily.get("date","")) and int(m.daily.get("id",-1)) in range(DAILY.size()): return
	var index := int(Time.get_unix_time_from_datetime_string(today)/86400)%DAILY.size()
	m.daily = {"date":today,"id":index,"count":0}

func event(m: Dictionary,id: int):
	roll(m)
	if int(m.daily.id)!=id: return
	var n := int(m.daily.get("count",0))
	if n>=TARGETS[id]: return
	m.daily.count = n+1
	if n+1==TARGETS[id]:
		m.days += 1
		daily_done = true

func earn(m: Dictionary,id: int):
	if m.dares & (1<<id): return
	m.dares |= 1<<id
	selected = id
	won.append(id)

func parry(m: Dictionary,sword: bool,perfect: bool):
	event(m,1)
	if perfect: event(m,3)
	if sword:
		steel += 1
		if not perfect: flawless = false

func returned(m: Dictionary):
	event(m,1)
	event(m,2)
	m.returns += 1
	if m.returns>=3: earn(m,1)

func score(d,outcome: String):
	var m: Dictionary = d.record.data
	behind = maxi(behind,d.tactics.blob-d.tactics.you)
	if outcome=="miss" and not d.ranged and not d.boxing: flawless = false
	if outcome!="hit": return
	event(m,0)
	if d.mode=="toy" and d.bouncing and d.kicked: earn(m,5)
	if d.tactics.you<10: return
	event(m,4)
	if not used_duck: earn(m,0)
	if behind>=5: earn(m,2)
	if steel>0 and flawless: earn(m,3)
	if m.streak>=5: earn(m,4)

func daily_text(m: Dictionary) -> String:
	roll(m)
	var id := int(m.daily.id)
	var count := int(m.daily.get("count",0))
	return "Today · "+DAILY[id]+"   "+("Done" if count>=TARGETS[id] else "%d/%d"%[count,TARGETS[id]])

func daily_prize(m: Dictionary) -> String:
	return "Daily complete · 1 sunshine stamp" if m.days==1 else "Daily complete · %d sunshine stamps"%m.days

func result(m: Dictionary,t: float) -> String:
	if not won.is_empty():
		var i := int(t/2.7)%(won.size()+int(daily_done))
		if i==won.size(): return daily_prize(m)
		return "Earned · "+REWARDS[won[i]]+"   ·   See Challenges"
	if daily_done: return daily_prize(m)
	return daily_text(m)

func draw(d,s,t: float):
	var m: Dictionary = d.record.data
	d.label(s.at(d,0,-151),"Challenges",s.INK,23)
	d.label(s.at(d,0,-119),daily_text(m),s.GREEN,17)
	d.label(s.at(d,0,-95),"Sunshine stamps  %d  ·  First stamp grows a plant"%m.days,s.INK,14)
	for id in 6:
		var x := (id%3-1)*135
		var y := -50 if id<3 else 3
		var earned: bool = (m.dares & (1<<id))!=0
		s.button(d,"dare"+str(id),REWARDS[id],x,y,128,id==selected)
		if earned:
			d.hud.draw_circle(s.at(d,x+54,y-16),8*d.unit,s.GOLD,true,-1,true)
			d.hud.draw_circle(s.at(d,x+54,y-16),3*d.unit,s.GREEN,true,-1,true)
	var active: bool = (m.dares & (1<<selected))!=0
	preview(d,s,s.at(d,-153,72),selected,0.72,t)
	d.label(s.at(d,36,60),TASKS[selected],s.INK,16)
	var detail: String = "Unlocked · "+REWARDS[selected] if active else "Reward · "+REWARDS[selected]
	if not active and selected==1: detail += "  %d/3"%m.returns
	if not active and selected==4: detail += "  %d/5"%m.streak
	d.label(s.at(d,36,91),detail,s.GREEN,16)
	s.button(d,"sketches","Scrapbook",-90,143,171)
	s.button(d,s.back,"Back",90,143,171,true)

func celebrate(d):
	var m: Dictionary = d.record.data
	if not m.style or m.calm or not (m.dares & 8) or d.tactics.you<10: return
	for i in 27:
		var u := clampf((d.phase-0.09*(i%8))/1.71,0,1)
		if u<=0 or u>=1: continue
		var p := Vector2((i+0.5)*d.screen.x/27.0+18*d.unit*sin(18*u+i),d.screen.y*u*u)
		d.hud.draw_line(p,p+Vector2.from_angle(18*u+i)*9*d.unit,d.Model.BRASS,4*d.unit,true)

func relax(d):
	var m: Dictionary = d.record.data
	if not m.style: return
	var middle: Vector2 = d.camera.unproject_position(d.rig.actor.to_global(Vector3(0,1,0)))
	var size: float = middle.y-d.camera.unproject_position(d.rig.actor.to_global(Vector3(0,1.8,0))).y
	if m.dares & 16:
		var pos := middle+Vector2(0,0.81)*size
		d.hud.draw_arc(pos-Vector2(0,1.26)*size,1.26*size,0.90,2.24,27,Color("b63f31"),size*0.21,true)
		d.hud.draw_line(pos+Vector2(0.54,-0.09)*size,pos+Vector2(0.81,0.36)*size,Color("b63f31"),size*0.216,true)
	if m.dares & 32 and not d.training_visit():
		for i in 3:
			var turn: float = i*TAU/3+(0.0 if m.calm else d.clock*3.6)
			var pos := middle+Vector2(1.35*cos(turn),-0.45-1.44*absf(sin(turn)))*size
			d.hud.draw_circle(pos,0.153*size,[d.TEAL,d.RUST,d.Model.BRASS][i],true,-1,true)

func spotlight(d,s,t: float,promotion: bool):
	var m: Dictionary = d.record.data
	var pos: Vector2 = s.at(d,0,-66)
	var bounce := 0.0 if m.calm else sin(PI*smoothstep(0,0.54,t))
	for i in 9:
		var dir := Vector2.from_angle(i*TAU/9)
		var a: Vector2 = pos+dir*Vector2(108,27)*d.unit
		d.hud.draw_line(a,a+dir*(6+9*bounce)*d.unit,s.GOLD,3*d.unit,true)
	if not won.is_empty(): preview(d,s,pos,won[0],1.08+0.18*bounce,t)
	else: s.icon(d,pos,7,1.08+0.18*bounce,t)
	var title: String = "Rank up  ·  "+d.tempo.TITLES[d.tempo.rank_id(m)] if promotion else "Unlocked  ·  "+REWARDS[won[0]]
	d.label(s.at(d,0,-12),title,s.GREEN,18)

func preview(d,s,pos: Vector2,id: int,k: float,t: float):
	var h: Node2D = d.hud
	var sway := 0.0 if d.record.data.calm else sin(t*5)*0.09
	var scale: Vector2 = Vector2.ONE*d.unit*k
	if id==0:
		h.draw_set_transform(pos+Vector2.RIGHT*15*scale.x,-0.18+sway,scale*0.36)
		d.Player.blade(h,false,true)
	elif id==1:
		h.draw_set_transform(pos,-0.36+sway,scale)
		h.draw_line(Vector2(-45,0),Vector2(36,0),s.INK,12,true)
		h.draw_line(Vector2(-45,0),Vector2(-9,0),s.GOLD,6,true)
		h.draw_line(Vector2(-9,0),Vector2(36,0),s.INK,24,true)
		h.draw_line(Vector2(-9,0),Vector2(36,0),Color("59babc"),18,true)
		for x in [0,9]: h.draw_line(Vector2(x,-9),Vector2(x,9),s.PAPER,3,true)
	elif id==2:
		h.draw_set_transform(pos,sway,scale*0.54)
		d.Player.glove(h,true)
	else:
		s.icon(d,pos,7 if id==3 else 1,k,t)
		h.draw_set_transform(pos,0,scale)
		if id==4:
			h.draw_line(Vector2(-20,14),Vector2(20,14),s.RED,8,true)
			h.draw_line(Vector2(12,14),Vector2(20,27),s.RED,7,true)
		if id==5:
			for i in 3:
				h.draw_circle(Vector2(32*(i-1),-18+beat_height(t,i)),6,[s.RED,s.GREEN,s.GOLD][i],true,-1,true)
	h.draw_set_transform(Vector2.ZERO)

func beat_height(t: float,i: int) -> float:
	return 9*sin(6*t+i*TAU/3)
