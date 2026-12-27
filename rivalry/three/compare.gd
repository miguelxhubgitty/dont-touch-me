extends "res://three/duel.gd"
## A shared rightward exchange. The selector never loads a profile or starts a match.
enum Trial { CAMERA, SWING, IMPACT_FX }
const TABS := ["Camera", "Swing", "Impact"]
const DETAILS := ["Closer camera", "Camera + aimed swing", "Aimed swing + impact effects"]
var selected := Trial.CAMERA
var pill := StyleBoxFlat.new()

func start_visit():
	pass

func check_script() -> String:
	return "res://three/check_compare.gd"

func _ready():
	super._ready()
	plan = {"cuts":[0],"guard":0,"easy":false}
	start = Motion.drawn()
	change("ready")
	layout()

func aimed() -> bool:
	return selected!=Trial.CAMERA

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

func pose():
	if mode=="ready":
		var rest := Motion.drawn()
		rest.squash = 0.012*sin(clock*2.07)
		rest.lid = 0.09+0.91*smoothstep(0,0.09,absf(fmod(clock,3.87)-2.43))
		current = start.toward(rest,smoothstep(0,0.36,phase))
		apply_pose(current,0,0,0)
		return
	super.pose()

func draw_hud():
	if paused:
		super.draw_hud()
		return
	draw_trail()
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
