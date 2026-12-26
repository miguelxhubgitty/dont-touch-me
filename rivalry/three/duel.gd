extends "res://three/exchange.gd"
## Standalone, in-memory sword match. Keep the single-swing scene as a control.
const Motion := preload("res://three/strokes.gd")
const Tactics := preload("res://three/tactics.gd")
const PERFECT := 0.81
const STEP := 0.45
const SETTLE := 0.72
const PASS := 0.36
const RIM := 0.477
const TEAL := Color("296b66")
const RUST := Color("964322")
var tactics := Tactics.new()
var opening := -1
var trail := PackedVector2Array()
var trail_start := 0.0
var contact := Vector2.ZERO
var plan: Dictionary
var cut := 0
var perfect := false
var more := false
var guard := 0
var disc: Node3D
var x := 0.0
var launch_x := 0.0
var wind := Steel.WIND
var current := Motion.drawn()
var start := Motion.drawn()
var recoil := Motion.drawn()
var taunt_trial := "--taunt" in OS.get_cmdline_user_args()

func _ready():
	disc = rig.buckler(self)
	super._ready()
	camera.position = Vector3(0,1.27,4.86)
	camera.look_at(Vector3(0,1,0))
	pose()

func check_script() -> String:
	return "res://three/check_duel.gd"

func framing() -> Vector2:
	return Vector2(16.65,12.6)

func aimed() -> bool:
	return true

func layout():
	trail.clear()
	super.layout()
	restart_cut()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		restart_cut()

func restart_cut():
	# A pause or rotation can eat a swipe. Re-cue this same cut, including
	# its original guard decision, without rolling a new turn.
	if mode=="cut":
		brace()
		pose()

func direction() -> Vector2:
	return Steel.CUTS[plan.cuts[cut]]

func prepare():
	plan = tactics.decide(x)
	guard = 0
	cut = 0
	more = false
	perfect = false
	if plan.hop==0:
		begin_step()
	else: brace()

func begin_step():
	launch_x = x
	start = current
	change("hop")

func brace():
	# Keep a held pointer captured until release, but consume its old stroke.
	trace.clear()
	trail.clear()
	start = current
	wind = Steel.WIND + (0.36 if plan.easy else 0.0)
	perfect = false
	more = false
	change("brace")
	if not paused: cue("box_raise",0.9+0.09*cut)

func deflect():
	perfect = caught>=PERFECT
	more = not perfect and cut+1<plan.cuts.size()
	tactics.blocked(cut==1 and plan.cuts.size()==2)
	guard = plan.guard if not more and not perfect else 0
	if guard: tactics.reveal_guard()
	start = current
	var side := 1.0 if current.twist>=0 else -1.0
	recoil = Motion.recoil(side,more,perfect)
	change("block")
	cue("jump_land",1.53 if perfect else 1.26)

func resolve(outcome: String):
	if outcome=="miss":
		var hit := Geometry2D.get_closest_point_to_segment(screen/2,steel.edge[0],steel.edge[1])
		contact = (hit-screen/2)/unit
	start = current
	tactics.resolve(outcome)
	change(outcome)
	if outcome=="hit": cue("squish",1.17)
	if outcome=="miss": cue("jump_land",0.81)
	if outcome=="guarded": cue("box_raise",1.44)

func press(p: Vector2):
	if paused or (mode!="reading" and p.distance_to(menu_at())<=27*unit):
		super.press(p)
		if paused: restart_cut()
		return
	if mode=="reading" and on_body(p):
		tactics = Tactics.new(opening)
		opening = tactics.leads[0]
		current = Motion.drawn()
	elif mode in ["reply","taunt"]:
		var covered := behind_guard(p)
		if not covered and not on_body(p): return
		var centre := camera.unproject_position(rig.actor.to_global(Vector3(0,0.90,0.72)))
		tactics.observe(1 if p.x>=centre.x else -1)
		resolve("guarded" if covered else "hit")
		return
	super.press(p)

func behind_guard(p: Vector2) -> bool:
	if not disc.visible: return false
	var centre := camera.unproject_position(disc.global_position)
	var rim := camera.unproject_position(disc.to_global(Vector3.RIGHT))
	return p.distance_squared_to(centre)<=centre.distance_squared_to(rim)

func step(delta: float):
	if paused: return
	clock += delta
	phase += delta * (0.625 if slow and mode in ["brace","cut","reply","hop","taunt"] else 1.0)
	# Evaluate the outgoing pose up to the boundary before changing states.
	var before := mode
	pose()
	match mode:
		"notice":
			if phase>=1.35: prepare()
		"brace":
			if phase>=wind:
				change("cut")
				cue("slide",1.18+0.045*cut)
		"cut":
			if phase>=OPEN and (trail.is_empty() or phase-trail_start>=0.015):
				trail_start = phase
				trail.append(visible_tip())
				if trail.size()>21: trail.remove_at(0)
			if phase>=IMPACT: resolve("miss")
		"block":
			if phase>=RECOVER:
				if more:
					cut += 1
					if plan.hop==cut:
						begin_step()
					else: brace()
				else: change("reply")
		"hop":
			if phase>=STEP:
				x = plan.goal
				cue("jump_land",1.08)
				brace()
		"reply":
			if phase>=COUNTER: resolve("escape")
		"miss","hit","escape","guarded":
			if phase>=SETTLE:
				start = current
				guard = 0
				if tactics.over():
					launch_x = x
					change("result")
				elif taunt_trial and mode=="miss" and tactics.blob%3==0:
					change("taunt")
				else: prepare()
		"taunt":
			if phase>=COUNTER:
				prepare()
		"result":
			if phase>=2.52:
				x = 0
				clear_pointer()
				change("reading")
	if mode!=before: pose()

func pose():
	if mode in ["reading","notice"]:
		disc.visible = false
		super.pose()
		if mode=="notice":
			# Make room for an eventual sidestep towards the book.
			place_book(smoothstep(0.57,0.99,phase))
		return
	var p := Motion.Pose.new()
	var shield := 0.0
	var stow := 0.0
	var reset := 0.0
	match mode:
		"brace":
			var u := clampf(phase/wind,0,1)
			p = start.toward(Motion.loaded(direction(),x),smoothstep(0.0,0.9,u))
			p.squash += 0.063*sin(TAU*u)*sin(PI*u)
			p.lift -= 0.09*sin(PI*u)
			if direction()==Vector2.DOWN: p.dip += 0.225*sin(PI*u)
		"cut":
			var u := clampf((phase-OPEN)/(IMPACT-OPEN),0,1)
			p = Motion.swing(direction(),u,x) if aimed() else Motion.original(u)
			if phase<OPEN:
				p = Motion.loaded(direction(),x).toward(p,smoothstep(0,OPEN,phase))
		"block":
			var bounce := smoothstep(Steel.HOLD,RECOVER,phase)
			p = start.toward(recoil,bounce)
			# Pull back before swinging the parried blade out to the side.
			p.depth *= 1.0-bounce
			p.shift -= 2.34*x*bounce*(1.0-bounce)
			shield = bounce
		"hop":
			var t := smoothstep(0,STEP,phase)
			x = lerpf(launch_x,plan.goal,t)
			p = start.toward(start,0.0)
			var height := 0.378 if absf(launch_x-plan.goal)>0.6 else 0.234
			p.rise = height*4*t*(1-t)
			p.lean += (plan.goal-launch_x)*0.135*sin(TAU*t)
			p.squash -= 0.162*sin(PI*t)
			p.gaze = signf(plan.goal-launch_x)*0.081*sin(PI*t)
		"reply":
			p = recoil.toward(recoil,0.0)
			p.squash += 0.027*sin(TAU*phase/COUNTER)
			shield = 1.0
		"miss","hit","escape","guarded":
			var side := 1.0 if start.twist>=0 else -1.0
			var target := Motion.recoil(side,false,false)
			target.stare = 0.0
			target.glare = 1.0
			target.squash = 0.0
			target.dip = -0.972
			if mode=="miss" and aimed():
				var sweep := 1.0-pow(1.0-clampf(phase/PASS,0,1),2)
				var follow := start.toward(Motion.finish(direction(),x),sweep)
				p = follow.toward(target,smoothstep(PASS,SETTLE,phase))
			else:
				p = start.toward(target,smoothstep(0,SETTLE,phase))
			var pulse := sin(PI*clampf(phase/0.36,0,1))
			if mode=="hit":
				p.rise += 0.18*pulse
				p.squash += 0.135*pulse
				p.lid = 1.0-0.945*pulse
				p.lean -= 0.153*side*pulse
			if mode=="miss" and not aimed():
				p.squash += 0.09*pulse
				p.lean += 0.081*side*pulse
				p.twist += 0.27*side*pulse
				p.yaw += 0.324*side*pulse
			shield = 1.0-smoothstep(0.09,0.45,phase)
		"taunt":
			p = start.toward(start,0)
			var wave := sin(PI*clampf(phase/COUNTER,0,1))
			p.lid -= 0.81*wave
			p.dip += 0.9*wave
			p.squash -= 0.09*wave
		"result":
			stow = smoothstep(0.72,1.53,phase)
			reset = smoothstep(1.71,2.52,phase)
			var side := signf(start.twist)
			var rest := Motion.Pose.new()
			rest.twist = 3.06*side
			rest.yaw = PI*side
			rest.roll = PI/2+side*1.44
			rest.dip = 0.18
			p = start.toward(rest,stow)
			var bounce := sin(PI*stow)
			x = launch_x*(1-stow)
			p.rise = absf(launch_x)*0.36*bounce
			p.glare = 1.0-smoothstep(1.08,1.89,phase)
			if tactics.you>=Tactics.GOAL:
				p.dip += 0.135*sin(phase*27)*(1.0-stow)
				p.gaze = 0.09*side*(1.0-stow)
				p.glare *= 1.0-sin(PI*clampf(phase/1.26,0,1))
			else:
				p.dip -= 0.54*sin(PI*clampf(phase/0.81,0,1))
				p.squash -= 0.09*sin(PI*clampf(phase/1.08,0,1))
			p.gaze += reset*0.054*sin(clock*2.7)
	current = p
	apply_pose(p,shield,stow,reset)

func place_book(amount: float):
	rig.book.position.x -= 0.54*amount
	rig.book_shadow.position.x = rig.book.position.x

func apply_pose(p: Motion.Pose, shield: float, stow: float, reset: float):
	var breathe := sin(clock*2.07)*0.013*reset
	var height := 1.0-p.squash+breathe
	var wide := 1.0+p.squash*0.54
	var origin := Vector3(x+p.shift,p.rise,p.depth)
	var body := Basis(Vector3.RIGHT*wide,Vector3(p.lean,height,0),Vector3.BACK*wide)
	rig.actor.transform = Transform3D(body,origin)
	rig.base_shadow.position = Vector3(origin.x,0.006,p.depth)
	var spread := wide*(1.0-0.27*p.rise)
	rig.base_shadow.scale = Vector3(spread,1,spread)
	rig.expression(Vector2(p.gaze,-0.054*reset),p.lid,p.glare,p.stare)
	_book_pose(1.35,reset,breathe)
	place_book(1.0-smoothstep(0.0,0.45,reset))
	rig.shoulder.position = origin+Vector3(p.lean*0.51,p.lift*height,0)
	rig.shoulder.rotation.y = p.twist
	rig.fist.position = Vector3(0,0,1.026*wide)
	rig.sword.rotation = Vector3(p.dip,p.yaw-p.twist,p.roll)
	rig.fist.visible = stow<1.0
	rig.flash.visible = mode=="cut" or (mode=="block" and phase<Steel.HOLD)
	var t := phase if mode=="cut" else caught
	rig.flash.position.z = lerpf(0.45,1.62,clampf(t/IMPACT,0,1))
	rig.flash.scale.z = 1.0+1.8*smoothstep(PERFECT-0.018,PERFECT,t)
	rig.blade_shadow.visible = rig.fist.visible
	rig.blade_shadow.position = rig.sword.to_global(Vector3(0,0,1.08))
	rig.blade_shadow.position.y = 0.012
	rig.blade_shadow.rotation.y = p.yaw
	rig.blade_shadow.scale.z = cos(p.dip)
	steel.edge = PackedVector2Array([screen_point(0.387),screen_point(Model.LENGTH-0.09)])
	disc.visible = guard!=0 and shield>0
	if disc.visible:
		var radius := RIM*shield
		var pos := origin+Vector3(guard*(0.477+0.36*(1-shield)),0.90*height,1.08)
		disc.transform = Transform3D(camera.basis.scaled(Vector3.ONE*radius),pos)
	hud.queue_redraw()

func draw_hud():
	if mode=="reading" or paused:
		super.draw_hud()
		return
	draw_trail()
	foreground()
	var mid := screen.x/2
	var bar := Vector2(mid,33*unit)
	for i in [-1,0,1]:
		hud.draw_circle(menu_at()+Vector2(9*i,0)*unit,3*unit,Model.INK,true,-1,true)
	var pulse := 1.0-smoothstep(0.09,0.45,phase)
	for side in [-1,1]:
		var player: bool = side<0
		var count := tactics.you if player else tactics.blob
		var ink := TEAL if player else RUST
		var at := bar+Vector2(27*side,0)*unit
		var scored := mode==("hit" if player else "miss")
		hud.draw_circle(at,(17+ (3*pulse if scored else 0))*unit,ink,true,-1,true)
		label(at,str(count),Model.IVORY,18)
		label(bar+Vector2(72*side,0)*unit,"You" if player else "Blob",ink,16)
	var hint := ""
	var color := Model.INK
	match mode:
		"notice": hint = "First to 10"
		"brace","cut":
			if cut>0: hint = "Again!"
			elif tactics.blocks<3 or tactics.misses>0 or plan.easy: hint = "Swipe across the blade"
			if mode=="cut" and phase>=PERFECT:
				var tip := visible_tip()
				for i in 4:
					var ray := Vector2.from_angle(PI*i/2)*unit
					hud.draw_line(tip+ray*3,tip+ray*12,Color("b26b27"),2.7*unit,true)
		"block","hop":
			if more: hint = "Again!"
			elif perfect: hint = "Perfect!"
		"reply":
			color = TEAL
			hint = "Tap the open side!" if guard else ("Perfect! Tap him!" if perfect else "Tap him!")
		"taunt": hint = "He's showing off!"
		"guarded": hint = "He saw that coming!"
		"hit":
			color = TEAL
			hint = "Got him!"
		"miss":
			color = RUST
			hint = "He got you!"
		"escape": hint = "He recovered!"
		"result":
			color = TEAL if tactics.you>=Tactics.GOAL else RUST
			hint = "You win!" if tactics.you>=Tactics.GOAL else "He wins!"
	if hint!="":
		label(Vector2(mid,minf(screen.y-26*unit,screen.y/2+216*unit)),hint,color,22 if mode=="result" else 18)
	draw_contact()

func visible_tip() -> Vector2:
	return camera.unproject_position(rig.sword.to_global(Model.TIP))

func draw_trail():
	if mode=="cut":
		for i in range(1,trail.size()):
			var fade := float(i)/trail.size()
			hud.draw_line(trail[i-1],trail[i],Color(0.22,0.42,0.52,0.48*fade),unit*(1+3*fade),true)

# Effects use the actual hit position, never feed back into picking or timing.
func foreground():
	if mode=="block":
		var u := clampf(phase/RECOVER,0,1)
		var ring := 18+90*(1.0-pow(1.0-u,3))
		for i in 2:
			var radius := (ring-12*i)*unit
			var ink := Color("bf762d") if i==0 else Model.IVORY
			hud.draw_arc(anchor,radius,0,TAU,72,Color(ink,1-u),unit*(5-3*u),true)
		for i in 12:
			var ray := Vector2.from_angle(TAU*i/12+0.27)*unit
			var tail := anchor+ray*ring
			hud.draw_line(tail,tail+ray*(45 if i%3 else 81)*(1-u),Color(Model.BRASS,1-u),3*unit,true)
	elif mode=="miss" and phase<PASS:
		var point := screen/2+contact*unit
		var u := phase/PASS
		var fade := 1.0-smoothstep(0.18,1,u)
		var axis := direction().normalized()
		var across := Vector2(-axis.y,axis.x)
		if axis.x<0: across = -across
		# Span the viewport along the actual cut, including on rotation.
		var length := 1.0/maxf(absf(axis.x)/screen.x,absf(axis.y)/screen.y)
		var extent := length*0.6
		if axis.x==0: extent = screen.y/2-(63+absf(contact.y))*unit
		var front := lerpf(0.0,extent,smoothstep(0,0.36,u))
		var back := lerpf(-extent,front,smoothstep(0.12,1,u))
		for layer in 3:
			var ribbon := PackedVector2Array()
			var tint: Color = [Color("874128"),Color("f6ac58"),Model.IVORY][layer]
			var width: float = [19.8,16.2,9.0][layer]*unit*fade
			for side in [-1,1]:
				for i in 37:
					var t := float(i if side<0 else 36-i)/36
					var dx := lerpf(back,front,t)
					var y := 0.09*dx-0.27*dx*dx/length
					ribbon.append(point+axis*dx+across*(y+side*width*sin(PI*t)))
			if front-back>1 and width>0.09:
				hud.draw_colored_polygon(ribbon,Color(tint,fade))
