extends "res://three/exchange.gd"
## One optional, disposable return shot. No profile, skills or mixed deck.
const Props := preload("res://three/fort_props.gd")
const WIND := 2.07
const REACH := 0.81
const END := REACH+0.90
const RETURN := 0.63
const SPLIT := 0.54
const LAUNCH := Vector3(0.81,1.71,-0.36)
const RANGE_IN := Vector3(0.126,1.026,3.51)
const RANGE_OUT := Vector3(0.036,0.945,3.825)
const TARGET := Vector3(0,0.54,0.45)
const TEAL := Color("296b66")
const RUST := Color("964322")
var props := Props.new()
var centre := Vector2.ZERO
var radius := 0.0
var origin := Vector3.ZERO
var return_spin := 0.0
var stroke := Vector2.RIGHT
var swing_tip := Vector2.ZERO
var handle := Vector2(0.54,1)
var fresh := false
var you := 0
var blob := 0
var last := ""

func _ready():
	props.build(self,rig)
	super._ready()
	camera.position = Vector3(0,1.27,4.86)
	camera.look_at(Vector3(0,1,0))
	pose()

func framing() -> Vector2:
	return Vector2(16.65,12.6)

func check_script() -> String:
	return "res://three/check_fort.gd"

func layout():
	super.layout()
	recue()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready(): recue()

func recue():
	if mode=="cut":
		clear_pointer()
		fresh = false
		change("brace")
		phase = WIND-0.72
		pose()

func press(p: Vector2):
	if paused or (mode!="reading" and p.distance_to(menu_at())<=27*unit):
		super.press(p)
		if paused: recue()
		return
	match mode:
		"reading": super.press(p)
		"ready":
			if on_body(p):
				change("brace")
				cue("tap_success")
		"cut":
			if phase>=REACH:
				fresh = true
				swing_tip = p
				handle = Vector2(-0.54 if p.x<centre.x else 0.54,1)
				trace.append(p)
				sample_time = clock
		"reply":
			if on_body(p):
				you += 1
				last = "Got him!"
				change("hit")
				cue("squish",1.17)

func drag(p: Vector2):
	if paused or not fresh or mode!="cut" or trace.is_empty(): return
	var a := trace[-1]
	if a.is_equal_approx(p): return
	if clock-sample_time>0.18:
		trace.clear()
		trace.append(a)
	trace.append(p)
	if trace.size()>24: trace.remove_at(0)
	sample_time = clock
	swing_tip = p
	var travel := trace[0].distance_to(p)
	if travel<27*unit: return
	var near := Geometry2D.get_closest_point_to_segment(centre,a,p)
	var gap := near.distance_to(centre)/radius
	if gap>1.0: return
	# Crossing the rim on the way in must not turn every long stroke into a glance.
	var clean := gap<=0.72
	if not clean and (p-centre).dot(p-a)<0: return
	anchor = near
	stroke = trace[0].direction_to(p)
	origin = props.ball.position
	return_spin = props.ball.rotation.z
	fresh = false
	change("block" if clean else "glance")
	cue("jump_land",1.44 if clean else 0.99)
	pose()

func step(delta: float):
	if paused: return
	clock += delta
	var previous_phase := phase
	phase += delta*(0.625 if slow and mode in ["brace","cut","block","glance","reply"] else 1.0)
	match mode:
		"notice":
			if phase>=0.99: change("brace")
		"brace":
			if previous_phase<0.72 and phase>=0.72: cue("box_raise",0.81)
			if phase>=WIND:
				change("cut")
				fresh = false
				trace.clear()
				cue("slide",0.99)
		"cut":
			if previous_phase<REACH and phase>=REACH: cue("sign_settle",1.53)
			if phase>=END:
				fresh = false
				blob += 1
				last = "He got you!"
				change("miss")
				cue("jump_land",0.81)
		"block":
			if previous_phase<RETURN and phase>=RETURN: cue("box_raise",1.35)
			if phase>=RETURN+SPLIT: change("reply")
		"glance":
			if phase>=0.81:
				last = "Glanced away · No point"
				change("settle")
		"reply":
			if phase>=COUNTER:
				last = "He got away!"
				change("escape")
		"miss":
			if phase>=0.81: change("settle")
		"hit","escape","settle":
			if phase>=0.81:
				clear_pointer()
				change("ready")
	pose()

func incoming(t: float) -> Vector3:
	if t>=REACH: return RANGE_IN.lerp(RANGE_OUT,clampf((t-REACH)/0.90,0,1))
	var u := t/REACH
	# Leave a clear strip above the entire ribbon on short, wide displays.
	var height := lerpf(0.63,1.35,smoothstep(360,684,screen.y/unit))
	return LAUNCH.lerp(RANGE_IN,u)+Vector3.UP*height*4*u*(1-u)

func projectile():
	var at := LAUNCH
	var spin := 0.0
	var size := 0.0
	var squash := 0.0
	var fist := LAUNCH
	var reach := 0.0
	var amount := 0.0
	var tip := screen/2+Vector2(108,90)*unit
	var grip := Vector2(0.54,1)
	match mode:
		"brace":
			size = smoothstep(1.08,1.44,phase)
			var pull := sin(PI*smoothstep(1.26,WIND,phase))
			at += Vector3(0.36*pull,-0.279*pull,-0.54*pull)
			fist = at
			reach = size
			spin = -0.36*pull
			amount = smoothstep(1.26,1.89,phase)
		"cut":
			at = incoming(phase)
			fist += Vector3(-0.54,0.18,0.27)*smoothstep(0,0.27,phase)
			reach = 1.0-smoothstep(0.09,0.36,phase)
			amount = 1.0
			spin = -TAU*minf(phase/REACH,1)-maxf(0,phase-REACH)
			squash = 0.117*sin(PI*clampf((phase-REACH+0.09)/0.27,0,1))
			size = 1
			if fresh:
				var settle := smoothstep(0.09,0.27,clock-sample_time) if pointer==NONE else 0.0
				tip = swing_tip.lerp(tip,settle)
				grip = handle.lerp(grip,settle)
		"block","glance":
			var u := clampf(phase/RETURN,0,1)
			var follow := smoothstep(0.045,0.36,phase)
			tip = anchor+stroke*162*unit*follow
			grip = handle.rotated(stroke.x*0.54*follow)
			amount = 1.0-smoothstep(0.144,0.45,phase)
			if mode=="block":
				at = origin.lerp(TARGET,u*u)+Vector3(stroke.x,-stroke.y,0)*0.45*sin(PI*u)+Vector3.UP*0.45*sin(PI*u)
				size = 1.0-smoothstep(RETURN,RETURN+0.09,phase)
			else:
				at = origin+Vector3(stroke.x,-stroke.y,-0.27)*3.6*u
				size = 1.0-smoothstep(0.45,0.63,phase)
			spin = return_spin-TAU*u
			squash = 0.18*sin(PI*clampf(phase/0.135,0,1))
	props.hand(fist,reach)
	props.toss(at,spin,size,squash)
	centre = camera.unproject_position(at)
	radius = centre.distance_to(camera.unproject_position(at+Vector3.RIGHT*Props.RADIUS))
	props.swing(camera,tip,grip,amount)

func pose():
	if mode in ["reading","notice"]:
		props.cover(0,0,0)
		props.ball.visible = false
		props.hand(LAUNCH,0)
		props.bat.visible = false
		props.shade.visible = false
		super.pose()
		rig.fist.visible = false
		rig.blade_shadow.visible = false
		return
	var retreat := smoothstep(0,0.63,phase) if mode=="brace" else 1.0
	var fort := smoothstep(0.27,0.81,phase) if mode=="brace" else 1.0
	var burst := smoothstep(RETURN,RETURN+SPLIT,phase) if mode=="block" else 0.0
	var scatter := smoothstep(0.27,0.72,phase) if mode=="settle" else 0.0
	var opening := mode in ["reply","hit","escape"]
	if mode=="ready" or opening:
		fort = 0
		retreat = 0
	elif mode=="block": retreat *= 1.0-burst
	elif mode=="settle": retreat *= 1.0-scatter
	props.cover(fort,burst,maxf(burst,scatter))
	var rise := 0.36*sin(PI*retreat)
	var squash := 0.0
	var lean := 0.0
	var gaze := Vector2.ZERO
	var stare := 0.0
	var lid := 1.0
	match mode:
		"brace":
			squash = 0.405*sin(PI*smoothstep(0.54,1.44,phase))
			lean = 0.216*sin(PI*smoothstep(1.26,WIND,phase))
			gaze.x = 0.108*sin(PI*smoothstep(0.9,1.8,phase))
		"cut":
			lean = -0.216*sin(PI*clampf(phase/0.45,0,1))
			gaze.y = 0.09*sin(PI*clampf(phase/REACH,0,1))
		"block":
			stare = smoothstep(0,0.27,phase)
			squash = -0.18*sin(PI*burst)
		"glance","miss":
			stare = sin(PI*clampf(phase/0.81,0,1))
			lean = 0.18*stare
		"reply":
			stare = 1
			squash = 0.099*sin(PI*clampf(phase/0.27,0,1))
		"hit","escape":
			stare = 1.0-smoothstep(0,0.54,phase)
			var pulse := sin(PI*clampf(phase/0.36,0,1))
			if mode=="hit":
				lid -= 0.945*pulse
				squash = 0.216*pulse
				rise += 0.18*pulse
			else: lean = -0.18*pulse
		"ready":
			squash = 0.012*sin(clock*2.07)
			lid -= 0.9*(1-smoothstep(0,0.09,absf(fmod(clock,3.87)-2.43)))
	var wide := 1.0+0.54*squash
	rig.actor.transform = Transform3D(Basis(Vector3.RIGHT*wide,Vector3(lean,1.0-squash,0),Vector3.BACK*wide),Vector3(0,rise,-1.35*retreat))
	rig.base_shadow.position = Vector3(0,0.006,-1.35*retreat)
	rig.base_shadow.scale = Vector3.ONE*(1-0.27*rise)
	rig.expression(gaze,lid,1.0-stare,stare)
	_book_pose(1.35,0,0)
	projectile()
	hud.queue_redraw()

func draw_hud():
	if paused or mode=="reading":
		super.draw_hud()
		return
	for i in [-1,0,1]:
		hud.draw_circle(menu_at()+Vector2(9*i,0)*unit,3*unit,Model.INK,true,-1,true)
	var bar := Vector2(screen.x/2,33*unit)
	for side in [-1,1]:
		var at := bar+Vector2(27*side,0)*unit
		var ink := TEAL if side<0 else RUST
		hud.draw_circle(at,17*unit,ink,true,-1,true)
		label(at,str(you if side<0 else blob),Model.IVORY,18)
		label(bar+Vector2(72*side,0)*unit,"You" if side<0 else "Blob",ink,16)
	var hint := ""
	var color := Model.INK
	match mode:
		"brace": hint = "Wait for the ring"
		"cut":
			if phase<REACH: hint = "Wait for the ring"
			else:
				hint = "Swipe through it!"
				var r := radius+6*unit
				hud.draw_arc(centre,r,0,TAU,64,TEAL,7*unit,true)
				hud.draw_arc(centre,r,0,TAU,64,Model.IVORY,3*unit,true)
				for side in [-1,1]:
					var tip := centre+Vector2(r*0.72*side,0)
					for j in [-1,1]:
						hud.draw_line(tip,tip+Vector2(-12*side,j*9)*unit,Props.TRIM,3*unit,true)
			draw_contact()
		"block":
			if phase<RECOVER: draw_contact()
			color = TEAL
			hint = "Right back!"
		"glance": hint = "Glanced away · No point"
		"reply":
			color = TEAL
			hint = "Tap him!"
		"miss":
			color = RUST
			hint = last
			var t := clampf(phase/0.72,0,1)
			for i in 24:
				var dir := Vector2.from_angle(TAU*i/24)
				var pos := screen/2+(dir*(1.0-pow(1.0-t,2))*(72+27*(i%4))+Vector2.DOWN*90*t*t)*unit
				var ink: Color = [TEAL,Props.GOLD,RUST,Props.WOOD][i%4]
				hud.draw_line(pos,pos+dir.rotated(9*t)*12*unit,Color(ink,1.0-t),6*unit,true)
		"hit","escape","settle": hint = last
		"ready": hint = "Tap him for another throw"
	if hint!="": label(Vector2(bar.x,minf(screen.y-27*unit,screen.y/2+216*unit)),hint,color,18)
