extends RefCounted
## All pages use a centred 450 x 360 safe frame. No input reaches combat beneath them.
const M := preload("memory.gd")
const INK := Color("312b2b")
const PAPER := Color("fff8ea")
const GREEN := Color("266861")
const GOLD := Color("f1bd64")
const RED := Color("b54235")
const TITLES := ["Hands off!","Gotcha!","Return to sender","Cut short","Wrong side","Look over there!","Squeaked by","First victory","All washed up"]
const TASKS := ["Deflect a live attack","Land a counter poke","Block an uppercut, then poke","Perfect the first cut of a combo","Beat his cheek prediction","Poke during a duck distraction","Win from nine apiece","Win a duel","Return the balloon, then poke"]
var page := ""
var back := ""
var elapsed := 0.0
var latest := -1
var stamps: Array[int] = []
var revealed := 0
var result_seen := false
var selected := -1
var buttons := {}
var prize := ""
var details_from := ""
var mid_round := false
var preview := ""
var preview_time := 0.0

func earn(d,id: int):
	var m: Dictionary = d.record.data
	if m.feats & (1<<id): return
	m.feats |= 1<<id
	latest = id
	stamps.append(id)
	# A first soaking is worth remembering even if he also lost this duel.
	if id==8 or 8 not in stamps: m.souvenir = id
	preview = TITLES[id]
	preview_time = d.clock+1.17

func show(d,name: String):
	page = name
	elapsed = 0
	if name=="result":
		revealed = stamps.size() if result_seen else 0
		if result_seen:
			elapsed = stamp_delay(d)+0.45*stamps.size()+0.54
		elif not d.challenges.won.is_empty() or d.tempo.rank_id(d.record.data)>d.tempo.prior_rank:
			d.cue("prize",1.08)
		result_seen = true
	buttons.clear()
	d.clear_pointer()
	d.hud.queue_redraw()

func offer(d,during: bool):
	mid_round = during
	back = "continue" if during else "result"
	show(d,"reward")
	d.cue("wind",1.08)

func tick(d,dt: float):
	var old := elapsed
	if page=="result" and not d.record.data.calm and revealed<stamps.size() and elapsed>=revealed*0.45+stamp_delay(d):
		d.cue("stamp",0.99+revealed*0.09)
		revealed += 1
	elapsed += dt
	if page=="reward" and old<0.54 and elapsed>=0.54: d.cue("prize",1.26)
	if page=="demo" and prize==M.REBOUND and old<1.35 and elapsed>=1.35: d.cue("duck",0.99)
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
	if key.begins_with("dare"):
		d.challenges.selected = int(key.right(1))
		d.hud.queue_redraw()
		return
	if key.begins_with("path"):
		d.tricks.path = int(key.right(1))
		buttons.clear()
		d.hud.queue_redraw()
		return
	if key.begins_with("about"):
		details_from = page
		prize = M.PATHS[d.tricks.path][int(key.right(1))]
		show(d,"demo")
		return
	if key=="tree":
		show(d,details_from)
		details_from = ""
		return
	match key:
		"surrender","quit":
			if d.paused and not d.tactics.over(): show(d,key)
		"resume":
			show(d,"")
			d.paused = false
		"confirm":
			if page in ["surrender","quit"]: d.leave_match(page=="surrender")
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
		"sketches": show(d,"album")
		"challenges": show(d,"challenges")
		"earned":
			back = "result"
			d.challenges.selected = d.challenges.won[0]
			show(d,"challenges")
		"shop":
			back = "pause" if d.paused else "result"
			show(d,"shop")
		"play":
			show(d,"")
			d.press(d.screen/2)
		"rest": show(d,"")
		"settings": show(d,"settings")
		"privacy":
			var url: String = ProjectSettings.get_setting("rivalry/privacy","")
			if url.begins_with("https://"): OS.shell_open(url)
		"calm","style","haptics","assist":
			m[key] = not m[key]
			d.record.save()
			d.hud.queue_redraw()
		"retry":
			if d.record.warning.begins_with("Unable"):
				d.record.warning = ""
				d.record.save()
				d.hud.queue_redraw()
		M.TOY,M.LONGER,M.REBOUND,M.DECOY,M.WIDE,M.MASTER,M.RESCUE,M.REFLECT,M.SLAP,M.DOUBLE,M.BREAK,M.RIPOSTE:
			if d.record.unlock(key):
				for branch in M.PATHS.size():
					if key in M.PATHS[branch]: d.tricks.path = branch
				details_from = ""
				prize = key
				show(d,"demo")
				d.cue("wind")
		_:
			if key.is_valid_int():
				selected = int(key)
				if page=="album":
					elapsed = 0
					d.hud.queue_redraw()
				else: d.cue("tap_success")

func at(d,x,y) -> Vector2:
	return d.screen/2+Vector2(x,y)*d.unit

func button(d,key: String,text: String,x,y,w,active := false,height := 42.0):
	var rect := Rect2(at(d,x-w/2,y-height/2),Vector2(w,height)*d.unit)
	buttons[key] = rect
	paint_button(d,rect,text,active)

func paint_button(d,rect: Rect2,text: String,active: bool):
	var style := StyleBoxFlat.new()
	style.bg_color = GREEN if active else Color("efdfc7")
	style.set_corner_radius_all(roundi(18*d.unit))
	d.hud.draw_style_box(style,rect)
	d.label(rect.get_center(),text,PAPER if active else INK,16)

func dare(m: Dictionary) -> String:
	for i in [0,1,8,2,3,5,7,4,6]:
		if i==5 and M.TOY not in m.skills: continue
		if not (m.feats & (1<<i)): return "Try · "+TASKS[i]
	return "All nine sketches earned!"

func goal(d) -> String:
	var m: Dictionary = d.record.data
	if m.skills.size()==M.MAX_SKILLS: return "All tricks learned · %d hits" % m.touches
	var need: int = 10-m.touches%10
	var points: int = d.record.points()
	if points>0:
		if d.mode=="hit" and need==10: return "%d hits landed"%m.touches
		var ready := "1 point ready" if points==1 else "%d points ready"%points
		return "%s  ·  %d %s to next"%[ready,need,"hit" if need==1 else "hits"]
	return "%d more %s for a skill point" % [need,"hit" if need==1 else "hits"]

func progress(d,y: float,animated: bool):
	if d.record.data.skills.size()==M.MAX_SKILLS: return
	var total: int = d.record.data.touches%10
	var live: float = elapsed if animated and not d.record.data.calm else 1.8
	for i in 10:
		var pressed := smoothstep(0.045*i,0.045*i+0.18,live) if i<total else 0.0
		var point := at(d,(i-4.5)*13.5,y)
		d.hud.draw_circle(point,4.0*d.unit,Color("d9cbb5"),true,-1,true)
		if pressed>0:
			d.hud.draw_circle(point,4.5*d.unit*pressed,GREEN,true,-1,true)

# Keep the first parry reward above the contact flash. A successful
# poke already has its next goal under the score, so use the free lower row.
func notice(d):
	if preview_time<=d.clock or d.mode not in ["block","reply","hit","result"]: return
	var text := "New sketch · "+preview
	var unit: float = d.unit
	var y: float = d.safe_top+unit*78
	if d.mode in ["hit","result"]: y = minf(d.screen.y-d.safe_bottom-unit*57,d.screen.y/2+unit*144)
	var center := Vector2(d.screen.x/2,y)
	var width := ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(12,roundi(15*unit))).x
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(roundi(12*unit))
	box.bg_color = PAPER
	var size := Vector2(width+36*unit,25*unit)
	d.hud.draw_style_box(box,Rect2(center-size/2,size))
	d.label(center,text,GREEN,15)

func backing(d,centre: Vector2,w: float,h: float):
	var strip := StyleBoxFlat.new()
	strip.bg_color = PAPER
	strip.set_corner_radius_all(roundi(18*d.unit))
	var size: Vector2 = Vector2(w,h)*d.unit
	d.hud.draw_style_box(strip,Rect2(centre-size/2,size))

func deciding_point(d):
	var pos := at(d,0,0)
	var pulse := 0.0 if d.record.data.calm else sin(PI*smoothstep(0,0.9,d.phase-d.SETTLE))
	d.hud.draw_rect(Rect2(Vector2.ZERO,d.screen),Color("3927234a"))
	backing(d,pos,279+18*pulse,99)
	d.label(pos-Vector2(0,16*d.unit),"9   –   9",RED,27)
	d.label(pos+Vector2(0,19*d.unit),"Next point wins",INK,19)

func tally(d,y: float,animate := false):
	var m: Dictionary = d.record.data
	var win: bool = d.tactics.you>=d.Tactics.GOAL
	var count: bool = animate and not m.calm and d.phase<0.36
	var pop := sin(PI*smoothstep(0.27,0.72,d.phase)) if animate and not m.calm else 0.0
	var origin := Vector2(d.screen.x/2,y*d.unit)
	if not d.paused and page=="": backing(d,origin,342,36)
	d.label(origin-Vector2(90,0)*d.unit,"Matches won",INK,16)
	for player in [true,false]:
		var total: int = m.victories if player else m.losses
		if count and player==win: total -= 1
		var text := ("You  " if player else "Blob  ")+str(total)
		var centre: Vector2 = origin+Vector2(18 if player else 117,0)*d.unit
		d.label(centre,text,GREEN if player else d.RUST,18+roundi(6*pop) if player==win else 18)

func pause_menu(d):
	buttons.clear()
	var m: Dictionary = d.record.data
	d.hud.draw_rect(Rect2(Vector2.ZERO,d.screen),Color("fff7edef"))
	paint_button(d,d.button(0),"Normal speed" if d.slow else "Slower play",false)
	paint_button(d,d.button(1),"Sound on" if d.muted else "Mute",false)
	paint_button(d,d.button(2),"Resume",true)
	tally(d,d.screen.y/(2*d.unit)-144)
	d.label(at(d,0,-116),d.tempo.rank_text(m),GREEN,15)
	var tier: int = d.tactics.rival.level-1 if d.mode!="reading" else d.tactics.rival.tier(m)
	if tier>=0 and d.record.warning.is_empty():
		d.label(at(d,0,117),"Blob · "+d.tactics.rival.NAMES[tier],INK,15)
	button(d,"album","Scrapbook",-90,-27,170)
	var tricks := "Tricks · 1 pt" if d.record.points()==1 else "Tricks · %d pts"%d.record.points()
	button(d,"shop",tricks if m.skills.size()<M.MAX_SKILLS else "Your tricks",90,-27,170)
	button(d,"settings","Settings",-90,27,170)
	if not d.tactics.over():
		button(d,"surrender","Surrender",90,27,170)
		button(d,"quit","Quit",-90,81,170)
	save_status(d,139,"1 hit" if m.touches==1 else "%d hits"%m.touches)

func save_status(d,y: float,detail: String):
	var status: String = d.record.warning
	if status.begins_with("Unable"):
		d.label(at(d,-63,y),"Unable to save",RED,16)
		button(d,"retry","Retry save",90,y,144,true)
	elif status!="": d.label(at(d,0,y),status,RED,16)
	else:
		if d.record.prefix.is_empty(): detail += "  ·  Practice only"
		d.label(at(d,0,y),detail,INK,16)

func draw(d):
	var m: Dictionary = d.record.data
	var points: int = d.record.points()
	var t := 1.35 if m.calm else elapsed
	buttons.clear()
	d.hud.draw_rect(Rect2(Vector2.ZERO,d.screen),PAPER)
	if page=="settings":
		d.label(at(d,0,-144),"Settings",INK,26)
		button(d,"calm","Effects · "+("still" if m.calm else "full"),0,-99,288)
		button(d,"style","Earned looks · "+("on" if m.style else "off"),0,-51,288)
		button(d,"assist","Combat hints · "+("always" if m.assist else "auto"),0,-3,288)
		if OS.has_feature("android") or OS.has_feature("ios"):
			button(d,"haptics","Vibration · "+("still" if m.calm else ("on" if m.haptics else "off")),0,45,288)
		else: d.label(at(d,0,45),"Swipe in from outside to fool a guard.",GREEN,16)
		if ProjectSettings.has_setting("rivalry/privacy"):
			button(d,"privacy","Privacy Policy",0,93,216)
		button(d,"pause","Back",0,144,180,true)
	elif page=="challenges":
		d.challenges.draw(d,self,t)
	elif page in ["surrender","quit"]:
		var give := page=="surrender"
		d.label(at(d,0,-99),"Give him this match?" if give else "Quit this match?",INK,27)
		d.label(at(d,0,-54),"You  %d    –    %d  Blob"%[d.tactics.you,d.tactics.blob],GREEN,22)
		d.label(at(d,0,-9),"He wins. Your streak ends." if give else "Neither of you wins.",INK,18)
		var detail := "Earned progress stays."
		if d.record.prefix.is_empty():
			detail = "No progress saved"
		save_status(d,36,detail)
		button(d,"resume","Keep playing",-90,108,170,true)
		button(d,"confirm","Surrender" if give else "Quit",90,108,170)
	elif page=="album":
		d.label(at(d,0,-149),"Rivalry scrapbook",INK,24)
		for i in TITLES.size():
			var loc := at(d,(i-2)*72 if i<5 else (i-6.5)*72,-91 if i<5 else -28)
			var rect := Rect2(loc-Vector2(32,28)*d.unit,Vector2(64,56)*d.unit)
			d.hud.draw_rect(rect,GOLD if selected==i else Color("f1e5d3"))
			buttons[str(i)] = rect
			if m.feats & (1<<i):
				icon(d,loc,i,0.72,t if i==selected else 0.0)
			else: d.label(loc,"?",INK,20)
		if selected in range(TITLES.size()) and m.feats & (1<<selected):
			icon(d,at(d,-135,51),selected,1.17,t)
			d.label(at(d,36,32),TITLES[selected],GREEN,20)
			d.label(at(d,36,60),TASKS[selected],INK,15)
		elif selected in range(TITLES.size()):
			d.label(at(d,0,30),"To earn this sketch",GREEN,18)
			d.label(at(d,0,57),TASKS[selected],INK,16)
		else: d.label(at(d,0,36),dare(m),GREEN,16)
		d.label(at(d,0,90),"Win streak  %d   ·   Best chain  %d   ·   Best lead  %d"%[m.best,m.best_chain,m.best_margin],INK,14)
		var blocks := "1 block" if m.blocks==1 else "%d blocks"%m.blocks
		var hits := "1 hit" if m.touches==1 else "%d hits"%m.touches
		d.label(at(d,0,109),blocks+"   ·   "+hits,GREEN,13)
		button(d,"challenges","Challenges",-90,141,171)
		button(d,back,"Back",90,141,171,true)
	elif page=="result":
		var win: bool = d.tactics.you>=10
		var title := "You win!" if win else "He wins!"
		if d.tactics.surrendered: title = "You surrendered"
		d.label(at(d,0,-157),title+"   %d – %d" % [d.tactics.you,d.tactics.blob],INK,24)
		if d.record.warning!="": save_status(d,-117,"")
		else: tally(d,d.screen.y/(2*d.unit)-126)
		var promotion: bool = d.tempo.rank_id(m)>d.tempo.prior_rank
		var reward: bool = not d.challenges.won.is_empty()
		if (promotion or reward) and ((t<1.8 and not m.calm) or stamps.is_empty()):
			d.challenges.spotlight(d,self,t,promotion)
		elif stamps.is_empty():
			icon(d,at(d,0,-69),7 if win else 0,1.17,t)
			d.label(at(d,0,-12),d.tempo.rank_text(m),GREEN,16)
		else:
			draw_stamps(d,t)
		d.label(at(d,0,14),goal(d),INK,16)
		progress(d,32,true)
		if reward:
			buttons["earned"] = Rect2(at(d,-171,34),Vector2(342,36)*d.unit)
			var extra: int = d.challenges.won.size()-1
			var title_reward: String = d.challenges.REWARDS[d.challenges.won[0]]
			if extra>0: title_reward += " + %d more"%extra
			d.label(at(d,0,52),"View  ·  "+title_reward+"  >",GREEN,16)
		elif not d.tactics.surrendered and d.tactics.you==0:
			var tip := "After a block, tap him before he recovers."
			if d.tactics.blocks==0: tip = "Swipe through the arrows when they appear."
			d.label(at(d,0,52),tip,GREEN,16)
		elif d.tempo.best>d.tempo.old_best and d.tempo.best>=3:
			d.label(at(d,0,52),"New record  ·  %d blocks in a row"%d.tempo.best,GREEN,15)
		else: d.label(at(d,0,52),d.challenges.result(m,t),GREEN,15)
		button(d,"album","Scrapbook",-85,91,162)
		button(d,"shop",("Tricks · %d pt"%points if points==1 else "Tricks · %d pts"%points) if m.skills.size()<M.MAX_SKILLS else "Your tricks",85,91,162,points>0 and m.skills.size()<M.MAX_SKILLS)
		button(d,"rest","Let him rest",-85,143,162)
		button(d,"play","Rematch",85,143,162,true)
	else:
		d.tricks.draw(d,self,t)
	if d.record.warning!="" and page not in ["result","quit","surrender"]:
		d.label(at(d,0,168),d.record.warning,RED,13)

func key_burst(d,centre: Vector2,t: float):
	var u := smoothstep(0,0.54,t)
	var h: Node2D = d.hud
	h.draw_set_transform(centre,TAU*u,Vector2.ONE*d.unit*(0.63+u))
	h.draw_circle(Vector2.ZERO,36,GOLD,true,-1,true)
	h.draw_circle(Vector2.ZERO,30,PAPER,true,-1,true)
	for ray in 9:
		var dir := Vector2.from_angle(TAU*ray/9)
		h.draw_line(dir*45,dir*(45+27*sin(u*PI)),GOLD,4,true)
	h.draw_line(Vector2(-16,0),Vector2(16,0),GREEN,7,true)
	h.draw_line(Vector2(0,-16),Vector2(0,16),GREEN,7,true)
	h.draw_set_transform(Vector2.ZERO)

func demo_card(d,t: float):
	d.label(at(d,0,-144),"Wind-up Duck" if prize==M.TOY else prize,INK,25)
	if prize in [M.TOY,M.LONGER,M.REBOUND]:
		show_trick(d,t,true,false)
		d.label(at(d,0,42),"Tap the yellow button, then poke him.",GREEN,16)
	else:
		var a := 0.0 if d.record.data.calm else sin(PI*smoothstep(0,1.35,t))
		if prize in [M.WIDE,M.SLAP]:
			var h: Node2D = d.hud
			if prize==M.WIDE:
				h.draw_set_transform(at(d,27,-72),-0.54+0.45*a,Vector2.ONE*d.unit*0.45)
				d.Player.blade(h,false)
			else:
				h.draw_set_transform(at(d,-36+36*a,-90),-0.27+0.36*a,Vector2.ONE*d.unit*0.81)
				d.Player.glove(h)
			h.draw_set_transform(Vector2.ZERO)
		else:
			icon(d,at(d,0,-72),0 if prize in M.PATHS[1] else 1,1.35+0.27*a,t)
		d.label(at(d,0,36),d.tricks.TIP[prize],GREEN,16)
		var limit := 2 if prize in [M.WIDE,M.MASTER] else 1
		d.label(at(d,0,63),"%d per match"%limit,INK,15)
	var description: String = d.tricks.HELP[prize]
	if prize==M.TOY: description = "Interrupt a heavy, punch, combo or guard"
	d.label(at(d,0,0),description,INK,17)
	if details_from=="" and d.record.data.skills.size()==1:
		d.label(at(d,0,94),"Ready now" if d.paused or (mid_round and back=="continue") else "Ready for your next duel",GREEN,15)
	button(d,"tree" if details_from!="" else back,"Back to the duel" if details_from=="" and back=="continue" and mid_round else "Got it",0,138,216,true)

# A short preview on the reward page itself. Let the player see the
# wind-up, his attention move, a longer roll and the second chance.
func show_trick(d,t: float,demo: bool,reveal: bool):
	var still: bool = d.record.data.calm
	var repeat := 3.6 if prize==M.LONGER else 2.7
	var cycle := fmod(t,repeat)/repeat
	var run := 1.0
	var back_again := false
	if demo:
		run = cycle
		if prize==M.REBOUND:
			run = 1.0-absf(2*cycle-1)
			back_again = cycle>0.5
	if reveal: run = smoothstep(0.54,1.17,t)
	if still: run = 0.63
	var x := lerpf(-117.0,117.0,run) if demo else lerpf(36.0,90.0,run)
	var bob := 0.0 if still else absf(sin(t*13.5))*3.6
	var bounce := 0.0
	if reveal and not still: bounce = 18.0*sin(PI*smoothstep(0.54,0.99,t))
	if demo and prize==M.REBOUND and not still: bounce = 27.0*sin(PI*smoothstep(0.36,0.63,cycle))
	var centre := at(d,-54 if not demo else 0,-81 if reveal else -90)
	var unit: float = d.unit
	var aim := clampf((x-(0 if demo else -54))/90.0,-1,1)
	var h: Node2D = d.hud
	h.draw_set_transform(centre,aim*0.09,Vector2.ONE*unit)
	var body := PackedVector2Array()
	for i in 37:
		var a := PI*i/36
		body.append(Vector2(cos(a)*27,9-sin(a)*33))
	for i in 19:
		var a := PI*i/18
		body.append(Vector2(-cos(a)*27,9+sin(a)*8))
	h.draw_colored_polygon(body,INK)
	for side in [-1,1]:
		h.draw_circle(Vector2(side*9+aim*5,0),3.6,PAPER,true,-1,true)
	h.draw_set_transform(Vector2.ZERO)
	var duck := at(d,x,(-48.0 if demo else -72.0)-bounce-bob)
	var scale_duck := 0.9 if demo else 1.26
	if reveal and t<0.81 and not still:
		# Wind the gold key into the toy, then let it take off.
		var u := smoothstep(0.0,0.54,t)
		var key := duck+Vector2(-81+66*u,-18-18*sin(PI*u))*unit
		h.draw_set_transform(key,TAU*u,Vector2.ONE*unit)
		for side in [-1,1]:
			h.draw_arc(Vector2(9*side,0),9,0,TAU,27,GOLD,4,true)
		h.draw_line(Vector2.ZERO,Vector2(0,18),GOLD,6,true)
		h.draw_set_transform(Vector2.ZERO)
		var flare := smoothstep(0.45,0.81,t)
		if flare>0:
			for i in 9:
				var axis: Vector2 = Vector2.from_angle(i*TAU/9)*unit
				h.draw_line(duck+axis*(27+18*flare),duck+axis*(45+9*flare),Color(GOLD,1-flare),3*unit,true)
	if not still and (demo or bounce>0):
		for i in [-1,1]:
			var trail := duck+Vector2(36 if back_again else -36,6*i)*unit
			h.draw_line(trail,trail+Vector2(18 if back_again else -18,0)*unit,GOLD,2.7*unit,true)
	d.pastime.duck(h,duck,unit*scale_duck,0.0 if still else t,back_again)

func stamp_delay(d) -> float:
	return 1.8 if not d.challenges.won.is_empty() or d.tempo.rank_id(d.record.data)>d.tempo.prior_rank else 0.0

func draw_stamps(d,t: float):
	t -= stamp_delay(d)
	var total := stamps.size()
	var spacing := minf(76,378.0/total)
	var visible_count := total if d.record.data.calm else mini(total,1+int(t/0.45))
	for i in visible_count:
		var age := t-i*0.45
		var kick := 0.0 if d.record.data.calm else sin(PI*smoothstep(0,0.27,age))
		var size := minf(0.99,spacing/69.0)*(1+0.18*kick)
		var pos := at(d,(i-(total-1)*0.5)*spacing,-66-3*kick)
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
		8:
			# The next quiet room remembers the soaking.
			h.draw_set_transform(middle+Vector2(0,-54-3*beat)*s,0.09*beat-0.135,Vector2.ONE*s)
			rain_cover(h,1.0)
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
		8:
			h.draw_set_transform(pos+Vector2(0,-19-2*k)*scale_factor*d.unit,0.09*k-0.135,Vector2.ONE*0.405*scale_factor*d.unit)
			rain_cover(h,0.63)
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

func rain_cover(h: Node2D,handle: float):
	# A wonky little umbrella held clear of the eyes and the book.
	var cyan := Color("2995ac")
	var shade := Color("185571")
	h.draw_line(Vector2(0,-32),Vector2(0,0),shade,4,true)
	h.draw_line(Vector2(0,0),Vector2(51,0),shade,3,true)
	h.draw_line(Vector2(51,0),Vector2(51,63*handle),shade,4,true)
	h.draw_arc(Vector2(44,63*handle),7,0,PI,12,shade,4,true)
	for i in 4:
		var cloth := PackedVector2Array()
		for point in 10:
			var x := (float(point)/9+i-2)*27
			cloth.append(Vector2(x,-27*sqrt(maxf(0,1-pow(x/54,2)))))
		for point in 10:
			var x := (float(9-point)/9+i-2)*27
			cloth.append(Vector2(x,4.5+3.6*cos(PI*point/4.5)))
		h.draw_colored_polygon(cloth,cyan if i%2==0 else Color("7ed6df"))
		h.draw_polyline(cloth,shade,1.98,true)
	h.draw_circle(Vector2(0,-31),3.6,GOLD,true,-1,true)
