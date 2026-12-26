extends "res://three/duel.gd"
## A shared rightward exchange. The selector never loads a profile or starts a match.
enum Trial { CAMERA, SWING, IMPACT_FX }
const TABS := ["Camera", "Swing", "Impact"]
const DETAILS := ["Closer camera", "Camera + aimed swing", "Aimed swing + impact effects"]
const REACH := 2.16
const PASS := 0.36
var selected := Trial.CAMERA
var forward := Node3D.new()
var contact := Vector2.ZERO
var pill := StyleBoxFlat.new()

func check_script() -> String:
	return "res://three/check_compare.gd"

func _ready():
	super._ready()
	# Keep the room still. Only the actor, its shadow and the connected grip step in.
	add_child(forward)
	for part in [rig.actor,rig.base_shadow,rig.shoulder]:
		part.reparent(forward)
	camera.position = Vector3(0,1.27,4.86)
	camera.look_at(Vector3(0,1,0))
	plan = {"cuts":[0],"guard":0,"easy":false}
	start = Motion.drawn()
	change("ready")
	layout()

func framing() -> Vector2:
	# The shared layout derives the focal length from the shorter screen axis.
	return Vector2(16.65,12.6)

func prepare():
	# The parent calls this on completion. Wait for a deliberate replay.
	change("ready")

func play_trial(index: int):
	clear_pointer()
	voice.stop()
	selected = index
	tactics = Tactics.new()
	current = Motion.drawn()
	caught = 0
	brace()
	pose()

func restart_cut():
	if mode=="cut": play_trial(selected)

func tab(i: int) -> Rect2:
	var centre := Vector2(screen.x/2+(i-1)*108*unit,36*unit)
	return Rect2(centre-Vector2(51,24)*unit,Vector2(102,48)*unit)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and not paused:
		var choice := [KEY_A,KEY_B,KEY_C].find(event.keycode)
		if choice>=0: play_trial(choice)
		elif event.keycode==KEY_SPACE: play_trial(selected)
		return
	super._input(event)

func press(p: Vector2):
	if not paused:
		for i in 3:
			if tab(i).has_point(p):
				play_trial(i)
				return
		if mode=="ready" and on_body(p):
			play_trial(selected)
			return
	super.press(p)

func resolve(outcome: String):
	if outcome=="miss":
		var hit := Geometry2D.get_closest_point_to_segment(screen/2,steel.edge[0],steel.edge[1])
		contact = (hit-screen/2)/unit
	super.resolve(outcome)

func progress_at(t: float) -> float:
	return clampf((t-OPEN)/(IMPACT-OPEN),0,1)

func pose():
	forward.position.z = 0
	if mode=="ready":
		var rest := Motion.drawn()
		rest.squash = 0.012*sin(clock*2.07)
		rest.lid = 0.09+0.91*smoothstep(0,0.09,absf(fmod(clock,3.87)-2.43))
		current = start.toward(rest,smoothstep(0,0.36,phase))
		apply_pose(current,0,0,0)
		return
	if selected!=Trial.CAMERA:
		if mode=="cut" and phase>=OPEN:
			var u := progress_at(phase)
			forward.position.z = REACH*u*u
			current = incoming(u)
			apply_pose(current,0,0,0)
			return
		if mode=="miss":
			var sweep := 1.0-pow(1.0-clampf(phase/PASS,0,1),2)
			forward.position.z = REACH*(1.0-sweep)
			current = follow_through(sweep)
			apply_pose(current,0,0,0)
			return
		if mode=="block":
			var u := progress_at(caught)
			forward.position.z = REACH*u*u*(1.0-smoothstep(Steel.HOLD,RECOVER,phase))
	super.pose()

# Same release pose as A. Let the hand lead across the player's view while
# keeping the broad edge exposed. Closest approach coincides with the deadline.
func incoming(u: float) -> Motion.Pose:
	var p := Motion.swing(Vector2.RIGHT,0)
	var arc := u*(1.0+0.18*(1.0-u))
	var bow := sin(PI*u)
	p.twist += 1.80*arc
	p.yaw += 0.396*u
	p.dip += 0.081*bow-0.009*u
	p.roll = lerpf(p.roll,-0.18,arc)
	p.lift -= 0.045*u
	p.shift += 0.279*arc
	p.lean += 0.468*arc
	p.squash = -0.036*bow+0.045*u
	p.gaze *= 1.0-u
	return p

func follow_through(sweep: float) -> Motion.Pose:
	var finish := Motion.swing(Vector2.RIGHT,1.0)
	finish.twist = 1.53
	finish.yaw = 0.63
	finish.dip = 0.171
	finish.roll = -0.54
	finish.shift = 0.27
	var p := start.toward(finish,sweep)
	var rest := Motion.recoil(1,false,false)
	rest.stare = 0
	rest.glare = 1
	rest.squash = 0
	rest.dip = -0.972
	return p.toward(rest,smoothstep(PASS,SETTLE,phase))

func draw_hud():
	if paused:
		super.draw_hud()
		return
	if mode=="cut":
		for i in range(1,trail.size()):
			var fade := float(i)/trail.size()
			hud.draw_line(trail[i-1],trail[i],Color(0.22,0.42,0.52,0.48*fade),unit*(1+3*fade),true)
	if selected==Trial.IMPACT_FX: foreground()
	draw_contact()
	pill.set_corner_radius_all(roundi(18*unit))
	for i in 3:
		var rect := tab(i)
		var active := selected==i
		pill.bg_color = TEAL if active else Color("efe1d1")
		hud.draw_style_box(pill,rect)
		var badge := rect.get_center()-Vector2(31*unit,0)
		hud.draw_circle(badge,13.5*unit,Model.IVORY,true,-1,true)
		label(badge,"ABC"[i],TEAL if active else Model.INK,16)
		label(rect.get_center()+Vector2(15*unit,0),TABS[i],Model.IVORY if active else Model.INK,15)
	for i in [-1,0,1]:
		hud.draw_circle(menu_at()+Vector2(9*i,0)*unit,3*unit,Model.INK,true,-1,true)
	var below := Vector2(screen.x/2,minf(screen.y-27*unit,screen.y/2+207*unit))
	var hint := ""
	match mode:
		"ready":
			label(below-Vector2(0,27*unit),DETAILS[selected],TEAL,16)
			hint = "Tap him or choose a swing"
		"brace","cut": hint = "Swipe across the blade"
		"block": hint = "Blocked!"
		"reply": hint = "Tap him!"
		"hit": hint = "Got him!"
		"miss": hint = "He got you!"
		"escape": hint = "He recovered!"
	label(below,hint,Model.INK)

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
		var front := lerpf(0.0,screen.x*0.6,smoothstep(0,0.36,u))
		var back := lerpf(-screen.x*0.6,front,smoothstep(0.12,1,u))
		for layer in 3:
			var ribbon := PackedVector2Array()
			var tint: Color = [Color("874128"),Color("f6ac58"),Model.IVORY][layer]
			var width: float = [19.8,16.2,9.0][layer]*unit*fade
			for side in [-1,1]:
				for i in 37:
					var t := float(i if side<0 else 36-i)/36
					var dx := lerpf(back,front,t)
					var y := 0.09*dx-0.27*dx*dx/screen.x
					ribbon.append(point+Vector2(dx,y+side*width*sin(PI*t)))
			if front-back>1 and width>0.09:
				hud.draw_colored_polygon(ribbon,Color(tint,fade))
