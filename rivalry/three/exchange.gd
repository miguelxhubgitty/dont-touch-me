extends Node3D
## One exchange. Every run is fresh. No profile, progression or Alpha scene.
const Model := preload("model.gd")
const Steel := preload("res://rivalry/sword.gd")
const OPEN := 0.18
const IMPACT := 1.08
const RECOVER := 0.27
const COUNTER := 1.17
const NONE := -2
const MOUSE := -1

var rig := Model.new()
var camera := Camera3D.new()
var hud := Node2D.new()
var steel := Steel.new()
var voice := AudioStreamPlayer.new()
var screen := Vector2.ZERO
var unit := 1.0
var mode := "reading"
var phase := 0.0
var clock := 0.0
var paused := false
var slow := false
var muted := false
var checking: bool = "--verify" in OS.get_cmdline_user_args() and not ProjectSettings.get_setting("rivalry/candidate",false)
var caught := 0.0
var anchor := Vector2.ZERO
var pointer := NONE
var trace := PackedVector2Array()
var previous := PackedVector2Array()
var motion := 0.0
var pending: Variant = null
var touched := 0.0
var sample_time := 0.0

func _ready():
	add_child(camera)
	camera.position = Vector3(0,3.24,8.64)
	camera.look_at(Vector3(0,1.0,0))
	camera.current = true
	rig.build(self)
	add_child(hud)
	hud.draw.connect(draw_hud)
	add_child(voice)
	voice.volume_db = -9
	get_viewport().size_changed.connect(layout)
	layout()
	if checking:
		set_process(false)
		muted = true
		var checks = load(check_script()).new()
		add_child(checks)
		checks.run.call_deferred(self)

func check_script() -> String:
	return "res://three/check.gd"

func framing() -> Vector2:
	return Vector2(7.29,5.04)

func layout():
	clear_pointer()
	var old := screen
	screen = get_viewport().get_visible_rect().size
	if screen.x<1 or screen.y<1: return
	# Fix the viewpoint. Open the gate on the long side of the screen.
	var gate := framing()
	var focal := 8.64*minf(screen.x/gate.x,screen.y/gate.y)
	if mode=="block" and old.x>0 and old.y>0:
		var scale_ratio := focal/(8.64*minf(old.x/gate.x,old.y/gate.y))
		anchor = screen/2+(anchor-old/2)*scale_ratio
	camera.fov = rad_to_deg(2.0*atan(screen.y/(2.0*focal)))
	unit = minf(screen.x/450,screen.y/360)
	pose()

func cue(sound: String, pitch := 1.0):
	if muted: return
	voice.stream = preload("duel_sound.gd").fallback(sound)
	voice.pitch_scale = pitch
	voice.play()

func change(next: String):
	mode = next
	phase = 0
	pending = null
	previous = PackedVector2Array()
	motion = 0
	hud.queue_redraw()

func _process(delta: float):
	if paused: return
	step(minf(delta,0.09))

func step(delta: float):
	clock += delta
	phase += delta * (0.625 if slow and mode in ["brace","cut","reply"] else 1.0)
	match mode:
		"notice":
			if phase>=1.35:
				change("brace")
				cue("box_raise",0.9)
		"brace":
			if phase>=Steel.WIND:
				change("cut")
				cue("slide",1.18)
		"cut":
			if phase>=IMPACT:
				change("miss")
				cue("jump_land",0.81)
		"block":
			if phase>=RECOVER: change("reply")
		"reply":
			if phase>=COUNTER: change("escape")
		"miss","hit","escape":
			if phase>=1.62:
				change("reading")
				clear_pointer()
	pose()

# Orbital motion about the shoulder, with the wrist rotating in that frame.
# The base and tip never receive independent screen positions.
func pose():
	var reading := mode=="reading"
	var intro := phase if mode=="notice" else (0.0 if reading else 1.35)
	var brace := phase/Steel.WIND if mode=="brace" else (0.0 if reading or mode=="notice" else 1.0)
	var t := 0.0
	match mode:
		"cut": t = phase
		"block","reply","hit","escape": t = caught
		"miss": t = IMPACT+0.18*smoothstep(0,0.27,phase)
	var draw := smoothstep(0.81,1.35,intro)
	var wind := smoothstep(0.24,1.0,brace)
	var launch := smoothstep(0,OPEN,t)
	var pass_by := clampf((t-OPEN)/(IMPACT-OPEN),0,1.15)
	var arc := pass_by*(1.0+0.18*(1.0-pass_by))
	var turn := sin(PI*pass_by)
	var recover := 0.0
	if mode=="block": recover = smoothstep(Steel.HOLD,RECOVER,phase)
	elif mode in ["reply","hit","escape"]: recover = 1.0
	var hit := mode=="hit"
	var finish := mode in ["miss","escape","hit"]
	var stow := smoothstep(0.27,0.81,phase) if finish else 0.0
	var reset := smoothstep(1.08,1.62,phase) if finish else 0.0
	var startled := (recover if not hit else 1.0-smoothstep(0,0.27,phase))*(1.0-stow)
	var flinch := sin(PI*clampf(phase/0.36,0,1)) if hit else 0.0
	var attention := smoothstep(0.06,0.29,intro)*(1.0-reset)
	var load_weight := sin(TAU*brace)*sin(PI*brace)
	var breathe := sin(clock*2.07)*0.013*(1.0-attention)
	var squash := 0.15*sin(PI*smoothstep(0.0,0.21,intro))+0.063*load_weight
	squash += (0.117*wind*(1-launch)-0.036*turn+0.063*pass_by)*(1.0-stow)
	squash += -0.081*startled+0.135*flinch
	var shift := (-0.135*wind+0.27*arc)*(1.0-stow)-0.09*startled
	var lean := (-0.216*wind+0.45*arc)*(1.0-stow)-0.135*startled
	var origin := Vector3(shift,0.18*flinch,-0.207*flinch)
	var wide := 1.0+squash*0.54
	var height := 1.0-squash+breathe
	rig.actor.transform = Transform3D(Basis(Vector3.RIGHT*wide,Vector3(lean,height,0),Vector3.BACK*wide),origin)
	rig.base_shadow.position = Vector3(shift,0.006,origin.z)
	rig.base_shadow.scale = Vector3(wide,1,wide)
	var blink := 1.0-smoothstep(0.0,0.081,absf(fmod(clock,3.87)-2.43))
	var glare := smoothstep(0.27,0.57,intro)*(1.0-startled)*(1.0-reset)
	var gaze := Vector2(sin(clock*2.7)*0.054,-0.054)*(1.0-attention)
	gaze.x += (-0.036+0.072*arc)*draw*(1.0-stow)
	var lid := 1.0-maxf(blink*(1.0-attention),flinch)*0.94
	rig.expression(gaze,lid,glare,startled)
	_book_pose(intro,reset,breathe)
	# Lift from behind the left shoulder, brace, then let the torso lead the wrist.
	var twist := lerpf(-2.97,-1.08,draw)+0.252*brace-0.126*wind+0.18*launch+1.29*arc
	var yaw := lerpf(-PI,-1.08,draw)-0.567*wind+0.495*launch+2.34*pass_by
	var dip := lerpf(0.18,-1.26,draw)+0.315*brace+0.756*wind-0.072*launch+0.54*arc+0.288*turn
	var lift := 0.81+0.108*turn-0.09*load_weight
	var side := -1.0 if caught<0.72 else 1.0
	twist = lerpf(twist,side*1.29,recover)
	yaw = lerpf(yaw,side*1.32,recover)
	dip = lerpf(dip,-1.17,recover)
	lift = lerpf(lift,0.99,recover)
	if finish:
		var away := 1.0 if mode=="miss" else side
		twist = lerpf(twist,away*3.06,stow)
		yaw = lerpf(yaw,away*PI,stow)
		dip = lerpf(dip,0.18,stow)
	rig.shoulder.position = origin+Vector3(lean*0.51,lift*height,0)
	rig.shoulder.rotation.y = twist
	rig.fist.position = Vector3(0,0,1.026*wide)
	var roll := PI/2+0.9*yaw
	rig.sword.rotation = Vector3(dip,yaw-twist,roll)
	rig.fist.visible = draw>0.0 and stow<1.0
	rig.flash.visible = mode=="cut" or (mode=="block" and phase<Steel.HOLD)
	rig.flash.position = Vector3(0,0,lerpf(0.45,1.62,clampf(t/IMPACT,0,1)))
	rig.blade_shadow.visible = rig.fist.visible
	rig.blade_shadow.position = rig.sword.to_global(Vector3(0,0,1.08))
	rig.blade_shadow.position.y = 0.012
	rig.blade_shadow.rotation.y = yaw
	rig.blade_shadow.scale.z = cos(dip)
	steel.edge = PackedVector2Array([screen_point(0.387),screen_point(Model.LENGTH-0.09)])
	hud.queue_redraw()

func screen_point(along: float) -> Vector2:
	return camera.unproject_position(rig.sword.to_global(Vector3(0,0,along)))

func _book_pose(intro: float, reset: float, breathe: float):
	var close := smoothstep(0.36,0.63,intro)*(1.0-reset)
	var toss := smoothstep(0.57,0.99,intro)*(1.0-reset)
	# Push the spine out while closing so the pages clear his belly before
	# he sets the book down at the side. Retrace that arc on the return.
	var forward := 1.152+0.459*close
	var back := smoothstep(0.36,1.0,toss)
	rig.book.position = Vector3(-1.8*toss,lerpf(0.60+breathe,0.126,toss)+0.45*sin(toss*PI),lerpf(forward,0.144,back))
	rig.book.rotation = Vector3(-0.09*(1.0-toss),lerpf(0.45*close,-0.315,back),PI/2*toss)
	for i in 2:
		rig.covers[i].rotation.y = (i*2-1)*lerpf(0.36,1.413,close)
		rig.hands[i].visible = toss<0.09
	rig.book_shadow.position = Vector3(rig.book.position.x,0.009,rig.book.position.z)
	rig.book_shadow.visible = toss>0.18

# Intersect the tap ray with the actual stack of elliptical rings. Eye and
# weapon geometry never enlarge the target.
func on_body(p: Vector2) -> bool:
	var local := rig.actor.global_transform.affine_inverse()
	var a := local*camera.project_ray_origin(p)
	var d := local.basis*camera.project_ray_normal(p)
	# Sample across the short depth of this one actor, including the centre.
	var middle := -a.z/d.z
	for i in range(-18,19):
		var at := a+d*(middle+i*0.054)
		if Vector2(at.x,at.z/0.81).length()<rig.radius_at(at.y): return true
	return false

func clear_pointer():
	pointer = NONE
	trace.clear()
	previous = PackedVector2Array()
	pending = null
	motion = 0

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		clear_pointer()
		if mode!="reading": paused = true
		hud.queue_redraw()

func _input(event):
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	var mouse := event is InputEventMouse
	if not mouse and not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	var id: int = MOUSE if mouse else event.index
	var p: Vector2 = event.position
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if id==pointer and mode in ["brace","cut","reply","bash"]:
			if mouse and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
				clear_pointer()
			else: drag(p)
		return
	if mouse and event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.canceled:
		if pointer==id: clear_pointer()
	elif event.pressed:
		if pointer!=NONE: return
		clear_pointer()
		pointer = id
		press(p)
	elif id==pointer:
		if mode in ["cut","bash"]: drag(p)
		pointer = NONE

func press(p: Vector2):
	if paused:
		for i in 3:
			if not button(i).has_point(p): continue
			if i==0: slow = not slow
			if i==1:
				muted = not muted
				if muted: voice.stop()
				else: cue("tap_success")
			if i==2: paused = false
			hud.queue_redraw()
		return
	if mode!="reading" and p.distance_to(menu_at())<=27*unit:
		paused = true
		hud.queue_redraw()
		return
	match mode:
		"reading":
			if on_body(p):
				change("notice")
				cue("tap_success")
		"brace","cut":
			trace.append(p)
			sample_time = clock
			if mode=="cut" and phase>=OPEN: previous = steel.edge
		"reply":
			if on_body(p):
				change("hit")
				cue("squish",1.17)

func drag(p: Vector2):
	if paused or mode!="cut" or phase<OPEN or trace.is_empty():
		if not trace.is_empty(): trace[0] = p
		return
	var from := trace[-1]
	if from.is_equal_approx(p): return
	if clock-sample_time>0.12:
		previous = PackedVector2Array()
		pending = null
		motion = 0
		trace = PackedVector2Array([from])
	sample_time = clock
	trace.append(p)
	if trace.size()>18: trace.remove_at(0)
	motion += from.distance_to(p)
	var crossing = steel.crossing(from,p,previous)
	previous = steel.edge
	if pending!=null and clock-touched>Steel.HOLD: pending = null
	if crossing!=null and pending==null:
		pending = Geometry2D.get_closest_point_to_segment(crossing,steel.edge[0],steel.edge[1])
		touched = clock
	if pending==null or motion<32*unit: return
	var along := Geometry2D.get_closest_point_to_segment(pending,steel.edge[0],steel.edge[1])
	if along.distance_to(pending)>9*unit: return
	anchor = along
	caught = phase
	deflect()

func deflect():
	change("block")
	cue("jump_land",1.26)

func menu_at() -> Vector2:
	return Vector2(screen.x-36*unit,36*unit)

func button(i: int) -> Rect2:
	return Rect2(screen/2+Vector2(-126,-81+57*i)*unit,Vector2(252,48)*unit)

func label(at: Vector2, what: String, color: Color, size := 18):
	var px := maxi(12,roundi(size*unit))
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	hud.draw_string(font,(at+Vector2(-width/2,px*0.34)).round(),what,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func draw_hud():
	if paused:
		hud.draw_rect(Rect2(Vector2.ZERO,screen),Color("fff7edef"))
		for i in 3:
			var rect := button(i)
			var text: String = ["Slower play" if not slow else "Normal speed","Sound on" if muted else "Mute","Resume"][i]
			hud.draw_rect(rect,Color("366c66") if i==2 else Color("f0dfca"))
			label(rect.get_center(),text,Model.IVORY if i==2 else Model.INK)
		return
	if mode=="reading": return
	for i in [-1,0,1]:
		hud.draw_circle(menu_at()+Vector2(9*i,0)*unit,3*unit,Model.INK,true,-1,true)
	var hint := ""
	match mode:
		"brace","cut":
			if mode=="cut" or phase>=0.54: hint = "Swipe across the blade"
		"reply": hint = "Tap him!"
		"hit": hint = "Got him!"
		"miss": hint = "He got you!"
		"escape": hint = "He recovered!"
	if not hint.is_empty():
		label(Vector2(screen.x/2, maxf(36*unit,screen.y/2-171*unit)),hint,Model.INK)
	draw_contact()

func draw_contact(glint := true):
	if trace.size()>=2 and clock-sample_time<0.18:
		var fade := 1.0-smoothstep(0.045,0.18,clock-sample_time)
		hud.draw_polyline(trace,Color(Color("36776f"),fade),7*unit,true)
		hud.draw_polyline(trace,Color(Model.IVORY,fade),2*unit,true)
	if mode=="block" and glint:
		var spark := anchor
		var rise := phase/RECOVER
		if phase<Steel.HOLD:
			var star := PackedVector2Array()
			for i in 16:
				var r := (27.0 if i%4==0 else 15.0) if i%2==0 else 7.2
				star.append(spark+Vector2.from_angle(TAU*i/16-0.39)*r*unit)
			hud.draw_colored_polygon(star,Model.IVORY)
		for i in 9:
			var ray := Vector2.from_angle(TAU*i/9+0.15)*unit
			var a := spark+ray*(12+42*rise)
			var b := a+ray*(1.0-rise)*(26 if i%2 else 14)
			hud.draw_line(a,b,Color(Model.INK,1.0-rise),5*unit,true)
			hud.draw_line(a,b,Color(Color("ffda85"),1.0-rise),2.7*unit,true)
