extends "exchange.gd"
## Standalone sword match with its own rematch record. Keep the single-swing scene as a control.
const Attitude := preload("attitude.gd")
const Motion := preload("strokes.gd")
const Tactics := preload("tactics.gd")
const Memory := preload("memory.gd")
const Pastime := preload("pastime.gd")
const CHECK_BEAT := 0.45
const QUICK_CHARGE := 0.45
const HEAVY_HOLD := 0.36
const PERFECT := 0.81
const MIN_CROSS := 0.81
const STEP := 0.45
const SETTLE := 0.72
const PASS := 0.36
const RIM := 0.477
const TEAL := Color("296b66")
const RUST := Color("964322")
var scraps := preload("scraps.gd").new()
var tempo := preload("tempo.gd").new()
var tricks := preload("tricks.gd").new()
var challenges := preload("challenges.gd").new()
var kicked := false
var buckler := preload("shield.gd").new()
var room := preload("studio.gd").new()
var safe_top := 0.0
var safe_bottom := 0.0
var safe_right := 0.0
var gloves := preload("boxing.gd").new()
var mixed := true
var boxing := false
var effects := preload("duel_sound.gd").new()
var shot := preload("return_shot.gd").new()
var ranged := false
var practice_return := false
var gesture := 0
var exchanges := 0
var jab_ready := false
var jab_time := 0.0
var rushed := false
var wind_origin := Vector2.ZERO
var early_swings := 0
var took_bait := false
var feedback := ""
var feedback_until := 0.0
var entry_cue_until := 0.0
var wary := false
var sent_back := false
var visit := 0
var toy_turn := -9
const Feint := preload("feint.gd")
var practice_feints: bool = ProjectSettings.get_setting("rivalry/feints",false) and not checking
var trick := Feint.NONE
var wink := 0.0
var drawing_sword := false
var stowing_sword := false
var ended_boxing := false
var last_poke := Vector2.ZERO
var push := Vector2.ZERO
var impact_hold := 0.0
var decider := false
var baited := false
var parry_run := 0
var boasting := false
var cheeky := false
var parry_axis := Vector2.ZERO
var wrong_axis := Vector2.ZERO
var retry := false
const Player := preload("player_weapon.gd")
var record := Memory.new()
var pastime: Pastime
var greeting := 0
var toy_cooldown := 0.0
var lure := 0.0
var rebound := false
var bouncing := false
var toy_end := -1.0
var exit_x := 0.0
var travel_back := false
var toy_style := StyleBoxFlat.new()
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
	start_visit()
	mixed = pastime!=null
	if not OS.has_feature("web") and (mixed or practice_return):
		var title := "Balloon practice" if practice_return else "The Living Duel"
		if practice_feints: title = "Feint practice"
		elif mixed and record.prefix.is_empty(): title += " · Practice"
		get_window().title = "DTM · Alpha 0.2.0 · "+title
	effects.build(self)
	shot.build(self)
	gloves.build(self,rig)
	disc = rig.buckler(self)
	super._ready()
	if mixed: room.build(self,rig)
	camera.position = Motion.EYE
	camera.look_at(Motion.LOOK)
	if record.data.news and record.points()>0:
		scraps.offer(self,true)
		scraps.mid_round = false
	pose()
	if mixed: room.place(self)
	if ProjectSettings.get_setting("rivalry/candidate",false):
		print("DUEL_READY · native candidate · sound actions ",effects.samples.size())

func cue(sound: String,pitch := 1.0):
	if not mixed and not practice_return:
		super.cue(effects.PUBLIC.get(sound,sound),pitch)
		return
	effects.play(self,"touch" if sound=="tap_success" else sound,pitch)

func start_visit():
	pastime = Pastime.new()
	pastime.build(self,rig)
	if checking or "--fresh" in OS.get_cmdline_user_args() or ProjectSettings.get_setting("rivalry/fresh",false):
		return
	var old := ""
	if not OS.has_feature("web") and not ProjectSettings.get_setting("rivalry/candidate",false):
		old = OS.get_user_data_dir().get_base_dir().path_join("DTM Rivalry Lab/rival")
	record.restore("user://rematch",old)
	opening = record.data.opening
	slow = record.data.slow
	muted = record.data.muted


func checkpoint():
	if not pastime: return
	record.data.known = tactics.known
	record.data.bet = tactics.hunch()
	if mixed: record.data.lean = tactics.lean
	tactics.rival.save(record.data)
	record.data.pair = tactics.last_pair
	record.data.opening = opening
	record.save()

func check_script() -> String:
	return "res://three/check_duel.gd"

func framing() -> Vector2:
	return Vector2(16.65,12.6)

func aimed() -> bool:
	return true

func layout():
	if OS.has_feature("android") or OS.has_feature("ios"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var viewport := get_viewport()
		safe = viewport.get_visible_rect().intersection(viewport.get_final_transform().affine_inverse()*safe)
		if safe.has_area():
			safe_top = safe.position.y
			safe_bottom = viewport.get_visible_rect().end.y-safe.end.y
			safe_right = viewport.get_visible_rect().end.x-safe.end.x
	trail.clear()
	scraps.buttons.clear()
	super.layout()
	restart_cut()
	hud.queue_redraw()

func menu_at() -> Vector2:
	return super.menu_at()+Vector2(-safe_right,safe_top)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		clear_pointer()
		if mode!="reading": paused = true
		effects.stop(self)
		restart_cut()
		hud.queue_redraw()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		effects.stop(self)
		restart_cut()

func restart_cut():
	if mode=="bash":
		clear_pointer()
		phase = 0
		pose()
		return
	# A pause or rotation can eat a swipe. Re-cue this same cut, including
	# its original guard decision, without rolling a new turn.
	if ranged:
		shot.recue(self)
		return
	if mode=="cut":
		plan.erase("fake")
		plan.erase("bluff")
		# The weapon change is over. Replaying it would flash a sword
		# during a punch or pull the gloves back into the floor.
		stowing_sword = false
		drawing_sword = false
		if boxing: plan.recue = true
		brace()
		pose()
	elif feinting():
		# On a break, resume in guard with the same committed attack.
		voice.stop()
		phase = Feint.RESET
		pose()

func direction() -> Vector2:
	return Steel.CUTS[plan.cuts[cut]]

func prepare():
	tactics.rival.fatigue = false
	tempo.surprise = false
	tempo.predicted = false
	tempo.offered = false
	buckler.raised = false
	buckler.missed = false
	baited = false
	boasting = false
	sent_back = false
	var putting_away := boxing or ranged
	shot.root.visible = false
	exchanges += 1
	var distance := Tactics.SWORD
	if practice_return: distance = Tactics.FAR
	elif practice_feints: distance = Tactics.CLOSE if exchanges%2==0 else Tactics.SWORD
	elif mixed: distance = tactics.distance(exchanges,visit)
	ranged = distance==Tactics.FAR
	boxing = distance==Tactics.CLOSE
	gesture = 0
	took_bait = false
	drawing_sword = putting_away and not boxing and not ranged
	stowing_sword = (boxing or ranged) and rig.fist.visible and not putting_away
	guard = 0
	cut = 0
	more = false
	perfect = false
	if ranged:
		plan = {"easy":not practice_return and tactics.relief(),"cuts":[],"hop":-1,"guard":0,"answer":0}
		tactics.rival.plan_attack(self)
		feedback = ""
		shot.begin(self,1 if visit%2==0 else -1)
		return
	if boxing:
		if tactics.rival.jab_turn==exchanges:
			# A fresh sword draw is a decoy. Commit to the jab before it appears.
			plan = {"cuts":[gloves.JAB],"fake":Feint.DRAW,"hop":-1,"guard":0,"easy":false,"answer":0}
			stowing_sword = false
		else:
			plan = choose_gloves()
			tactics.rival.plan_attack(self)
	else:
		plan = tactics.decide(x)
		# Only prior attacks inform a false start. One ordinary swing still follows.
		if practice_feints:
			plan.cuts = [plan.cuts[0]]
			plan.hop = -1
			plan.answer = 0
			plan.guard = 0
			plan.fake = Feint.BLADE
		elif mixed:
			var rival = tactics.rival
			if not rival.read_sword(self) and not rival.reserve_chain(self) and not rival.charge(self):
				read_defence()
				rival.plan_attack(self)
	tactics.rival.chain(self)
	if plan.has("fake"):
		# A remembered centre tap must still produce a visible shield.
		plan.bait_guard = plan.guard if plan.guard else (-1 if not tactics.replies.is_empty() and tactics.replies.back()<0 else 1)
	if plan.answer in [Tactics.HESITATE,Tactics.SINGLE,Tactics.SWEEP,Tactics.CHOP]: checkpoint()
	if plan.hop==0:
		begin_step()
	else: brace()

# Commit before the sword lifts. A range change always finishes a pair,
# and a perfect first parry can break it just like a second cut.
func read_defence():
	if plan.easy:
		if tactics.rival.level>=2 and tactics.blob-tactics.you>=3 and exchanges%3==0: boasting = true
		return
	# Showing off leaves him open. He cannot change his mind after the wind-up.
	if (record.data.run>=2 and tactics.turns==2) or (tactics.blob-tactics.you>=3 and exchanges%3==0):
		boasting = true
		plan.cuts.resize(1)
		plan.hop = -1
		plan.guard = 0
		plan.answer = 0
		return
	if parry_run>=3 and plan.answer==0 and exchanges>=tactics.next_trick:
		plan.fake = Feint.BLADE
		plan.cuts.resize(1)
		plan.hop = -1
		tactics.spend(Tactics.HESITATE)
		parry_run = 0
		return
	if plan.answer==Tactics.SINGLE and tactics.pressing():
		plan.fake = Feint.BLADE
		return
	if plan.answer!=0 or exchanges<tactics.next_trick: return
	# Once he's tried a guard, test a predictable block rhythm instead
	# of guarding the same spot for the rest of the match.
	var rhythm := tactics.pressing() and tactics.last_answer>=0 and tactics.early.count(true)>=3
	if rhythm or (early_swings>=2 and tactics.turns-tactics.last_answer>2):
		plan.fake = Feint.BLADE
		plan.cuts.resize(1)
		plan.hop = -1
		early_swings = 0
		tactics.spend(Tactics.HESITATE)
		if rhythm: tactics.next_trick = exchanges+2
	elif tactics.pressing() and plan.cuts.size()<=2 and exchanges>=tactics.next_change and exchanges-tactics.last_close>=2:
		plan.finish = switch_punch()
		plan.cuts.resize(1)
		plan.hop = -1
		tactics.next_change = exchanges+5
		tactics.next_trick = exchanges+2

func switch_punch() -> int:
	match tactics.last_stroke:
		Tactics.SWEEP: return gloves.HOOK
		Tactics.CHOP: return gloves.RISE
	return gloves.JAB

func choose_gloves() -> Dictionary:
	var first := tactics.gloves==1
	var easy := tactics.relief()
	var lead := gloves.HOOK if visit%3==2 else gloves.RISE
	var punches: Array = [lead] if first else [gloves.JAB,gloves.HOOK]
	if not first and (visit+tactics.gloves)%2==1: punches = [gloves.JAB,gloves.RISE]
	if easy:
		punches = [gloves.RISE]
	elif tactics.gloves>2 and tactics.blocks>=2:
		punches = [[gloves.HOOK,gloves.RISE],[gloves.JAB,gloves.JAB],[gloves.RISE]].pick_random()
	var chosen := {"cuts":punches,"hop":-1,"guard":0,"easy":easy,"answer":0}
	if tactics.counter and not easy and not practice_feints:
		# Use the other axis, then swap the rhythm on the next catch.
		var cross := gloves.RISE if tactics.last_stroke==Tactics.CHOP else gloves.HOOK
		chosen.cuts = [gloves.JAB,cross] if tactics.catches%2 else [cross,gloves.JAB]
		chosen.counter = true
		chosen.hand = tactics.covered_side
		return chosen
	var guess := tactics.next_guess()
	var ready := not easy and exchanges>=tactics.next_trick
	# Commit the response before the first glove lifts. A player can
	# deliberately teach the wrong habit and change direction on him.
	if not practice_feints and not first and ready and tactics.rival.level>=4 and tactics.rival.pressure>=3 and absi(guess)==1:
		chosen.guard = guess
		chosen.answer = guess
	elif not practice_feints and ready and guess in [Tactics.SWEEP,Tactics.CHOP]:
		chosen.cuts = [gloves.HOOK if guess==Tactics.SWEEP else gloves.RISE]
		chosen.answer = guess
		tactics.spend(guess)
	elif practice_feints or (ready and not first and (visit>0 or early_swings>=1 or tactics.gloves>2)):
		var number := floori(exchanges/2.0)-1 if practice_feints else visit+tactics.gloves-2
		chosen.fake = [Feint.JAB,Feint.DIP,Feint.PEEK,Feint.RETREAT][number%4]
		chosen.cuts = [[gloves.HOOK],[gloves.JAB],[gloves.JAB],[gloves.RISE]][number%4]
		early_swings = 0
		tactics.next_trick = exchanges+3
		tactics.last_answer = tactics.turns
	return chosen

func begin_step():
	launch_x = x
	start = current
	change("hop")

func feinting() -> bool:
	return mode=="brace" and trick!=Feint.NONE and phase<Feint.RESET

func bait_live() -> bool:
	return feinting() and phase>=Feint.START-0.09 and phase<Feint.STOP+0.09

func brace():
	tricks.slowing = false
	wrong_axis = Vector2.ZERO
	retry = false
	# Keep a held pointer captured until release, but consume its old stroke.
	trace.clear()
	trail.clear()
	gesture = 0
	jab_ready = false
	rushed = false
	trick = plan.get("fake",Feint.NONE) if cut==0 else Feint.NONE
	feedback = ""
	start = current
	wind = Steel.WIND + (0.36 if plan.easy else 0.0)
	if plan.get("answer",0)==Tactics.HESITATE: wind += CHECK_BEAT
	perfect = false
	more = false
	if boxing:
		var beat := floori(exchanges/2.0) if practice_feints else exchanges
		var hand: int = plan.get("hand",1 if (beat+visit)%2 else -1)
		gloves.windup(plan.cuts[cut],hand if cut==0 else -hand,x)
		if cut==0 and not plan.get("rush",false) and not plan.get("counter",false): wind += 0.36
	if trick!=Feint.NONE: wind = Feint.RESET+Feint.RELOAD
	elif cut==0: wind += plan.get("hold",0.0)
	if plan.has("heavy"):
		if plan.has("held"):
			wind += QUICK_CHARGE+(HEAVY_HOLD if plan.held else 0.0)
		else: wind += 0.63
	elif plan.has("chain") and cut>0: wind = 0.18
	tempo.windup(self)
	change("brace")
	if not paused: cue("equip",0.63 if plan.has("heavy") else 0.9+0.09*cut)

func advise(message: String):
	feedback = message
	feedback_until = clock+0.54

func _input(event):
	# A jab is a deliberate press and release on the pad, never a drag through it.
	if jab_ready and not paused and mode=="cut" and boxing and event.device!=InputEvent.DEVICE_ID_EMULATION:
		var finger: bool = event is InputEventScreenTouch and event.index==pointer
		var mouse: bool = event is InputEventMouseButton and pointer==MOUSE and event.button_index==MOUSE_BUTTON_LEFT
		if (finger or mouse) and not event.pressed:
			if not event.canceled and not trace.is_empty() and trace[0].distance_to(event.position)<27*unit and clock-jab_time<=0.36:
				anchor = trace[0]
				caught = phase
				deflect()
			jab_ready = false
	super._input(event)

func drag(p: Vector2):
	if mode=="bash":
		buckler.swipe(self,p)
		return
	if mixed and not paused and mode=="reply" and not trace.is_empty() and p.distance_to(trace[0])>=45*unit:
		if guard and behind_guard(p) and tricks.use(self,Memory.BREAK):
			buckler.raised = false
			guard = 0
			trace.clear()
			disc.visible = false
			phase = 0
			cue("perfect")
			return
		if boxing and on_body(p) and not behind_guard(p) and tricks.use(self,Memory.SLAP):
			trace.clear()
			press(p)
			return
	if mixed and not paused and mode=="reply" and guard and not trace.is_empty():
		# A deliberate fake starts in empty space. The next tap must be fresh.
		var delta_x := p.x-trace[0].x
		var target := camera.unproject_position(rig.actor.to_global(Vector3(0,0.9,0.72)))
		if not baited and absf(delta_x)>=45*unit and absf(p.y-target.y)<90*unit and absf(p.x-target.x)<117*unit:
			guard = -1 if p.x<target.x else 1
			baited = true
			phase = minf(phase,0.36)
			cue("bait",1.08)
			pose()
		return
	if mixed and not paused and mode=="cut" and not trace.is_empty():
		var stroke: Vector2 = p-trace[0]
		if stroke.length()>=36*unit and gesture==0:
			if absf(stroke.x)>absf(stroke.y)*1.35: gesture = Tactics.SWEEP
			elif absf(stroke.y)>absf(stroke.x)*1.35: gesture = Tactics.CHOP
		if not boxing and not ranged and tactics.rival.level==6 and phase>=OPEN and wrong_axis==Vector2.ZERO:
			observe_attempt(p,stroke)
	if ranged:
		shot.drag(self,p)
		return
	if mixed and not paused and mode=="brace" and not trace.is_empty() and p.distance_to(wind_origin)>=36*unit:
		if tempo.strike(self,p): return
		if phase<wind-0.18: rushed = true
		if bait_live(): took_bait = true
		if not feinting() and not tempo.live(self) and tactics.rival.guides(self):
			advise("Too soon · Watch the glove" if boxing else "Too soon · Watch the sword")
		return
	if not boxing:
		super.drag(p)
		return
	if paused or trace.is_empty() or trace[-1].is_equal_approx(p): return
	var a := trace[-1]
	if gloves.punch==gloves.JAB:
		if p.distance_to(trace[0])>=27*unit:
			jab_ready = false
			if phase>=OPEN and mode=="cut": advise("Jab · Tap, don’t swipe")
		return
	if mode!="cut" or phase<OPEN:
		trace[0] = p
		return
	if clock-sample_time>0.12:
		trace = PackedVector2Array([a])
		pending = null
	trace.append(p)
	if trace.size()>24: trace.remove_at(0)
	sample_time = clock
	# A short first segment may cross the ring before the swipe qualifies.
	# Remember only contact in this stroke and this live window.
	var nearest := Geometry2D.get_closest_point_to_segment(gloves.center,a,p)
	if nearest.distance_to(gloves.center)<=gloves.target_radius(unit):
		pending = nearest
		touched = clock
	var delta := p-trace[0]
	if delta.length()<32*unit: return
	if not gloves.accepts(delta):
		pending = null
		advise(gloves.HELP[gloves.punch])
		return
	if pending!=null and clock-touched<=Steel.HOLD:
		anchor = pending
		caught = phase
		deflect()

# Nearly parallel swipes cannot parry. A long stroke through the incoming
# line at screen centre can also precede the moving blade by a few frames.
# This observes the attempt only. Steel.crossing still decides actual hits.
func observe_attempt(p: Vector2, stroke: Vector2):
	if stroke.length()<36*unit or clock-sample_time>0.12: return
	var axis := stroke.normalized()
	var edge := steel.edge[0].direction_to(steel.edge[1])
	if absf(axis.cross(edge))>=MIN_CROSS: return
	var nearest := Geometry2D.get_closest_point_to_segment(screen/2,trace[0],p)
	var swept_centre := stroke.length()>=90*unit and nearest.distance_to(screen/2)<=18*unit
	if swept_centre or Geometry2D.segment_intersects_segment(trace[0],p,steel.edge[0],steel.edge[1])!=null:
		wrong_axis = axis

func deflect():
	parry_axis = Vector2.ZERO
	if mixed and not boxing and trace.size()>1:
		var stroke := trace[0].direction_to(trace[-1])
		var edge := steel.edge[0].direction_to(steel.edge[1])
		if absf(edge.cross(stroke))<MIN_CROSS:
			if tactics.rival.level==6 and wrong_axis==Vector2.ZERO and trace[0].distance_to(trace[-1])>=36*unit:
				wrong_axis = stroke
			pending = null
			advise("Swipe across the blade")
			return
		parry_axis = stroke
		tactics.rival.sword_defense(wrong_axis if retry else Vector2.ZERO,stroke)
	# Let a correction save the point. Only a clean parry can take the
	# initiative, cut the combo short or spend an earned gold-window use.
	perfect = wrong_axis==Vector2.ZERO and caught>=PERFECT
	if not perfect and wrong_axis==Vector2.ZERO and caught>=PERFECT-0.09 and not boxing:
		perfect = tricks.use(self,Memory.MASTER)
	if mixed and not boxing: parry_run += 1
	var switch_range: bool = plan.has("finish") and cut==plan.cuts.size()-1
	more = not perfect and (switch_range or cut+1<plan.cuts.size())
	if mixed: tempo.block()
	tactics.rival.parry(caught,perfect)
	tactics.blocked(not boxing and cut==1 and plan.cuts.size()==2)
	guard = plan.guard if not more and not perfect else 0
	if took_bait and not more and not perfect:
		guard = plan.bait_guard
	if guard: tactics.reveal_guard(guard)
	if not plan.has("heavy") and (buckler.eligible(self) or (plan.get("pressure_guard",false) and not more and not perfect and not boxing)):
		buckler.raised = true
		buckler.spent = true
		if not guard: guard = 1 if plan.cuts[0]%2==0 else -1
	var pair_lead: int = plan.cuts[0] if cut==0 and (switch_range or plan.cuts.size()==2) else -1
	if boxing: gloves.hold(current)
	else: tactics.intercept(caught,pair_lead,perfect)
	if mixed:
		scraps.earn(self,0)
		challenges.parry(record.data,not boxing,perfect)
		if not boxing and perfect and cut==0 and (switch_range or plan.cuts.size()>1): scraps.earn(self,3)
	record.data.blocks += 1
	checkpoint()
	start = current
	var side := 1.0 if current.twist>=0 else -1.0
	recoil = Motion.recoil(side,more,perfect)
	change("block")
	impact(0.072 if perfect else 0.036)
	var strike := "mitt" if boxing else "parry"
	cue("perfect" if perfect else strike,1.35 if perfect else 1.08)

func impact(duration: float):
	if mixed and not record.data.calm:
		impact_hold = duration
		if record.data.haptics and (OS.has_feature("android") or OS.has_feature("ios")):
			Input.vibrate_handheld(roundi(duration*1000))

func resolve(outcome: String):
	buckler.raised = false
	if outcome=="miss" and tactics.blob>=7 and tricks.use(self,Memory.RESCUE):
		outcome = "escape"
		cue("parry")
	if outcome=="miss": parry_run = 0
	if boxing:
		gloves.hold(current)
		contact = (gloves.center-screen/2)/unit
	elif buckler.missed:
		contact = (buckler.origin-screen/2)/unit
	elif not ranged and outcome=="miss":
		var hit := Geometry2D.get_closest_point_to_segment(screen/2,steel.edge[0],steel.edge[1])
		contact = (hit-screen/2)/unit
	start = current
	if not ranged and not boxing and outcome=="miss" and cut==0 and (plan.has("finish") or plan.cuts.size()==2): tactics.broken = 0
	if mode=="toy":
		toy_end = clock
		exit_x = toy_x()
		travel_back = bouncing or (sent_back and not rebound)
	if outcome=="hit":
		record.data.tricked = mode=="toy"
		if mixed and mode=="toy": record.data.ducks = mini(3,record.data.ducks+1)
		if mode!="toy": wary = false
	if mixed and not practice_feints: tactics.remember(outcome,gesture,ranged and shot.soaked)
	tactics.resolve(outcome,plan.has("heavy") and mode=="cut")
	tactics.rival.outcome(self,outcome)
	if practice_return:
		change(outcome)
		if outcome=="hit": cue("touch",1.17)
		elif outcome=="miss": cue("glass",0.9)
		return
	record.record(outcome=="hit",tactics.over())
	if mixed:
		tempo.finish(self,outcome)
		challenges.score(self,outcome)
	if tactics.over() and tactics.you==10 and tactics.blob>=8: record.data.last = "close"
	if mixed and outcome=="hit":
		scraps.earn(self,1)
		if boxing and gloves.punch==gloves.RISE and mode=="reply": scraps.earn(self,2)
		if guard and mode=="reply": scraps.earn(self,4)
		if mode=="toy": scraps.earn(self,5)
		if ranged and shot.soaked: scraps.earn(self,8)
		if tactics.over():
			if tactics.blob==9: scraps.earn(self,6)
			scraps.earn(self,7)
	checkpoint()
	change(outcome)
	if outcome in ["hit","miss","guarded"]: impact(0.054)
	if outcome=="hit": cue("touch",1.17)
	if outcome=="miss": cue("glass" if ranged else "thud",0.90)
	if outcome=="guarded": cue("thud",1.26)

func offer_toy() -> bool:
	if ranged or practice_return: return false
	if mixed:
		if toy_cooldown>0 or toy_turn==exchanges or Memory.TOY not in record.data.skills: return false
		if mode=="brace": return plan.has("heavy") or (boxing and phase>=0.27 and not feinting()) or cut>0
		return mode=="reply" and guard!=0
	return mode=="reply" and not perfect and toy_cooldown<=0 and (
		Memory.TOY in record.data.skills or record.points()>0)

func cast():
	buckler.raised = false
	if boxing: gloves.hold(current)
	toy_turn = exchanges
	sent_back = mixed and wary
	if sent_back and tricks.use(self,Memory.DECOY): sent_back = false
	kicked = sent_back
	challenges.used_duck = true
	cheeky = sent_back and record.data.ducks>=2
	if mixed: wary = not sent_back
	if Memory.TOY not in record.data.skills and not record.unlock(): return
	lure = 1.08 if record.data.tricked else 1.89
	if Memory.LONGER in record.data.skills: lure += 0.90
	if sent_back:
		record.data.tricked = false
		lure = 0.81
	rebound = Memory.REBOUND in record.data.skills
	bouncing = false
	guard = 0
	disc.visible = false
	toy_cooldown = 8.1
	start = current
	change("toy")
	cue("duck",0.81 if sent_back else 1.35)

func button(i: int) -> Rect2:
	if not mixed: return super.button(i)
	var centre: Vector2 = [Vector2(-90,-81),Vector2(90,-81),Vector2(90,81)][i]
	return Rect2(screen/2+(centre-Vector2(85,21))*unit,Vector2(170,42)*unit)

func finish_match():
	impact_hold = 0
	ended_boxing = boxing or ranged or not rig.fist.visible
	boxing = false
	ranged = false
	shot.root.visible = false
	guard = 0
	launch_x = x
	start = current
	change("result")

func leave_match(concede: bool):
	if not paused or tactics.over() or mode=="reading": return
	scraps.show(self,"")
	paused = false
	jab_ready = false
	toy_end = -1
	scraps.preview_time = 0
	trail.clear()
	if concede:
		tactics.surrendered = true
		record.record(false,true)
		record.data.last = "yield"
		checkpoint()
		finish_match()
	else:
		# Earned progress was checkpointed when awarded. Never score an abandoned turn.
		boxing = false
		ranged = false
		shot.root.visible = false
		x = 0
		change("reading")
		if not OS.has_feature("web") and not checking:
			effects.stop(self)
			get_tree().quit()
	pose()

func press(p: Vector2):
	if scraps.page!="":
		scraps.press(self,p)
		return
	if mixed and paused:
		for key in scraps.buttons:
			if scraps.buttons[key].has_point(p):
				scraps.press(self,p)
				hud.queue_redraw()
				return
	if paused or (mode!="reading" and p.distance_to(menu_at())<=27*unit):
		if not mixed and paused and can_unlock() and toy_button(true).has_point(p):
			if record.unlock(): cue("sign_settle")
			hud.queue_redraw()
			return
		super.press(p)
		if paused:
			effects.stop(self)
			scraps.buttons.clear()
			restart_cut()
		if record.data.muted!=muted or record.data.slow!=slow:
			record.data.muted = muted
			record.data.slow = slow
			record.save()
		return
	if mode=="ready" and practice_return:
		if on_body(p):
			prepare()
			cue("tap_success")
		return
	if ranged and mode in ["brace","cut"]:
		shot.press(self,p)
		return
	if mode=="bash":
		if phase>=buckler.WARN:
			trace.append(p)
			sample_time = clock
		return
	if mode=="reading" and not on_body(p):
		if mixed: entry_cue_until = clock+3.6
		return
	if mode=="reading":
		entry_cue_until = 0.0
		buckler.spent = false
		buckler.raised = false
		buckler.missed = false
		tricks.reset()
		tempo.begin(record.data)
		challenges.begin(record.data)
		impact_hold = 0
		decider = false
		parry_run = 0
		cheeky = false
		exchanges = 0
		visit = record.data.victories+record.data.losses
		toy_turn = -9
		early_swings = 0
		wary = record.data.tricked
		sent_back = false
		scraps.latest = -1
		scraps.stamps.clear()
		scraps.selected = -1
		scraps.result_seen = false
		greeting = record.data.bet
		if mixed and greeting==0 and absi(record.data.lean)>=5: greeting = signi(record.data.lean)
		tactics = Tactics.new(opening,record.data.known,greeting,record.data.pair)
		if mixed and not practice_feints and not ProjectSettings.get_setting("rivalry/fresh",false) and not "--fresh" in OS.get_cmdline_user_args():
			tactics.rival.start(record.data)
		toy_cooldown = 0.0
		tactics.lean = clampi(record.data.lean,-7,7) if mixed else 0
		opening = tactics.leads[0]
		current = Motion.drawn()
	elif offer_toy() and toy_button().has_point(p):
		cast()
		return
	elif mode=="block" and perfect and not boxing and not ranged and on_body(p) and tricks.use(self,Memory.RIPOSTE):
		change("reply")
		press(p)
		return
	elif mode in ["reply","taunt","toy"]:
		if mode=="toy" and sent_back: return
		var covered := mode!="toy" and behind_guard(p)
		if not covered and not on_body(p):
			if mode=="reply" and (guard or boxing): trace = PackedVector2Array([p])
			return
		if covered and tricks.use(self,Memory.DOUBLE):
			buckler.raised = false
			guard = 0
			phase = 0
			disc.visible = false
			cue("thud")
			return
		if covered and buckler.raised:
			buckler.charge(self)
			return
		var centre := camera.unproject_position(rig.actor.to_global(Vector3(0,0.90,0.72)))
		last_poke = (p-screen/2)/unit
		push = ((centre-p)/(54*unit)).limit_length(1.0)
		var band := camera.unproject_position(rig.actor.to_global(Vector3(0.225,0.90,0.72)))
		var middle := mixed and absf(p.x-centre.x)<absf(band.x-centre.x)
		tactics.observe(0 if middle else (1 if p.x>=centre.x else -1))
		resolve("guarded" if covered else "hit")
		return
	if mode=="brace":
		wind_origin = p
		tempo.armed = tempo.live(self) and not on_body(p)
		if bait_live() and ((boxing and gloves.on_bait(self,p)) or (trick==Feint.BLUFF and on_body(p))):
			took_bait = true
			rushed = true
	if mode=="cut" and boxing and gloves.punch==gloves.JAB:
		jab_ready = phase>=OPEN and p.distance_to(gloves.center)<=gloves.target_radius(unit)
		jab_time = clock
	if mode=="cut" and not boxing and wrong_axis!=Vector2.ZERO:
		retry = true
	super.press(p)

func behind_guard(p: Vector2) -> bool:
	if not disc.visible: return false
	var centre := camera.unproject_position(disc.global_position)
	var rim := camera.unproject_position(disc.to_global(Vector3.RIGHT))
	return p.distance_squared_to(centre)<=centre.distance_squared_to(rim)

func _process(delta: float):
	if mixed: room.place(self)
	# The small hold starts on compression, only after the input was judged.
	if not paused and scraps.page=="" and impact_hold>0 and phase>=0.036:
		var frozen := minf(impact_hold,delta)
		impact_hold -= frozen
		delta -= frozen
		if delta<=0: return
	if paused and scraps.page!="": scraps.tick(self,delta)
	else: super._process(delta)

func step(delta: float):
	if scraps.page!="":
		scraps.tick(self,delta)
		return
	if paused: return
	clock += delta
	toy_cooldown = maxf(0.0,toy_cooldown-delta)
	var prev := phase
	if mode=="cut" and not boxing and not ranged and phase>=0.81:
		if not tricks.slowing: tricks.slowing = tricks.use(self,Memory.WIDE)
		if tricks.slowing: delta *= 0.625
	var timed := mode in ["brace","cut","reply","hop","taunt","toy","bash"] or (ranged and mode in ["block","glance"])
	# Speed up the approach, never the time to cross a live weapon.
	if mode=="hop" or (mode=="brace" and not ranged and trick==Feint.NONE and not plan.easy and not tempo.offered):
		delta *= tactics.rival.pace
	phase += delta*(0.625 if slow and timed else 1.0)*(shot.speed if ranged and mode=="cut" else 1.0)
	# Evaluate the outgoing pose up to the boundary before changing states.
	var before := mode
	pose()
	if ranged and mode in ["brace","cut","block","glance"]:
		shot.step(self,prev)
		if mode!=before: pose()
		return
	match mode:
		"bash","topple":
			buckler.step(self,prev)
		"notice":
			if prev<0.54 and phase>=0.54 and mixed and not has_cup(): cue("book")
			if phase>=1.35: prepare()
		"brace":
			if trick!=Feint.NONE:
				if prev<Feint.START and phase>=Feint.START: cue("bait",1.44)
				if prev<Feint.STOP and phase>=Feint.STOP: voice.stop()
				if prev<Feint.RESET and phase>=Feint.RESET: cue("equip",1.17)
			if phase>=wind:
				tempo.armed = false
				feedback = ""
				if mixed:
					early_swings = mini(3,early_swings+1) if rushed else maxi(0,early_swings-1)
					trace.clear()
				if not boxing:
					tactics.known |= 1<<int(plan.cuts[cut])
					# A parry or a glove change can replace the planned last cut.
					if mixed: tactics.previous_tail = plan.cuts[cut]
				change("cut")
				cue("jab" if boxing else "slice",1.08+0.045*cut)
		"cut":
			if not boxing and phase>=OPEN and (trail.is_empty() or phase-trail_start>=0.015):
				trail_start = phase
				trail.append(visible_tip())
				if trail.size()>21: trail.remove_at(0)
			if phase>=IMPACT: resolve("miss")
		"block":
			if phase>=(gloves.RECOVER if boxing else RECOVER):
				if more:
					if plan.has("finish") and cut==plan.cuts.size()-1:
						close_in()
					else:
						cut += 1
						if plan.hop==cut: begin_step()
						else: brace()
				else:
					trace.clear()
					change("reply")
		"hop":
			if phase>=STEP:
				x = plan.goal
				cue("step",1.08)
				brace()
		"reply":
			if buckler.raised:
				if phase>=1.53: buckler.charge(self)
			elif phase>=COUNTER+(0.54 if plan.has("heavy") else (0.45 if boasting else 0.0)): resolve("escape")
		"toy":
			if phase>=lure:
				if rebound:
					rebound = false
					bouncing = true
					lure = 0.90
					if sent_back and Memory.LONGER in record.data.skills: lure += 0.90
					sent_back = false
					phase = 0
					cue("duck",1.17)
				else: resolve("escape")
		"miss","hit","escape","guarded","away":
			if phase>=SETTLE:
				if mixed and not decider and tactics.you==9 and tactics.blob==9:
					if phase<SETTLE+0.9:
						if prev<SETTLE: cue("wind",0.81)
						return
					decider = true
				start = current
				guard = 0
				if practice_return:
					ranged = false
					shot.root.visible = false
					clear_pointer()
					change("ready")
				elif tactics.over():
					finish_match()
				elif mixed and record.data.news:
					scraps.offer(self,true)
				elif not ranged and not boxing and taunt_trial and mode=="miss" and tactics.blob%3==0:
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
				if mixed:
					if record.data.news: scraps.offer(self,false)
					else: scraps.show(self,"result")
	if mode!=before: pose()

func close_in():
	# Keep this exchange's score, pointer and cooldown. Wind up from
	# the real recoil and use the same close-range lead as an ordinary punch.
	plan = {"cuts":[plan.finish],"hop":-1,"guard":0,"easy":false,"answer":0,"rush":true,"bait_guard":plan.get("bait_guard",1)}
	cut = 0
	boxing = true
	drawing_sword = false
	stowing_sword = true
	tactics.last_close = exchanges
	brace()

func training_visit() -> bool:
	return mixed and record.data.last!="yield" and record.data.blocks>0 and (record.data.streak>=2 or (record.data.victories+record.data.losses)%3==2)

func pose():
	if not boxing: gloves.stow()
	if ranged or (practice_return and mode=="ready"):
		var shot_pose := shot.pose(self) if ranged else Motion.drawn()
		if mode=="ready":
			shot_pose.squash = 0.012*sin(clock*2.07)
			shot_pose.lid = 0.1+0.9*smoothstep(0,0.09,absf(fmod(clock,3.87)-2.43))
		current = shot_pose
		wink = 0
		apply_pose(current,0,0,0)
		if pastime: pastime.place(rig,record.tea(),has_cup(),0,0,record.data.bet,clock)
		return
	if mode in ["reading","notice"]:
		disc.visible = false
		super.pose()
		if practice_return or (mixed and (mode=="reading" or visit%3!=1)):
			rig.fist.visible = false
			rig.blade_shadow.visible = false
		if mode=="notice":
			# Make room for an eventual sidestep towards the book.
			place_book(smoothstep(0.57,0.99,phase))
		if pastime:
			var intro := phase if mode=="notice" else 0.0
			var bet: int = greeting if mode=="notice" else record.data.bet
			var hold := 1.0-smoothstep(0.27,0.90,intro)
			if record.tea() or training_visit():
				_book_pose(1.35,0,0)
				place_book(1.0)
			pastime.place(rig,record.tea() and not training_visit(),has_cup(),hold,1.0-smoothstep(0.0,0.27,intro),bet,clock)
			if training_visit(): gloves.training(self,hold)
			if mode=="reading" and bet in [Tactics.SWEEP,Tactics.CHOP] and not record.data.calm:
				var glance := sin(clock*5.4)*0.153*(1-smoothstep(1.8,2.7,phase))
				rig.expression(Vector2(glance,0) if bet==Tactics.SWEEP else Vector2(0,glance),0.81,0.36,0)
		return
	var p := Motion.Pose.new()
	var shield := 0.0
	var stow := 0.0
	var reset := 0.0
	match mode:
		"brace":
			var answer: int = plan.get("answer",0)
			var delay := Feint.RESET if trick!=Feint.NONE else 0.0
			var u := clampf((phase-delay)/(Steel.WIND if answer==Tactics.HESITATE else wind-delay),0,1)
			if plan.get("held",false):
				# Ease to a stop at peak compression and release into the
				# ordinary loaded pose. The live trajectory stays identical.
				var hold := HEAVY_HOLD*smoothstep(0.54,1.08,phase)
				u = clampf((phase-hold)/(wind-HEAVY_HOLD),0,1)
			p = start.toward(Motion.loaded(direction(),x),smoothstep(0.0,0.9,u))
			p.squash += 0.063*sin(TAU*u)*sin(PI*u)
			p.lift -= 0.09*sin(PI*u)
			if direction()==Vector2.DOWN: p.dip += 0.225*sin(PI*u)
			if plan.has("chain") and cut>0:
				# Redirect directly from the parry. No second crouch or backswing.
				p = start.toward(Motion.loaded(direction(),x),smoothstep(0,1,u))
			elif plan.has("heavy"):
				var weight := sin(PI*u)
				p.squash += 0.18*weight
				p.lean += 0.09*signf(p.twist)*weight
				p.glare += 0.27*weight
			if trick==Feint.BLADE:
				p = Feint.blade(start,direction(),x,phase)
			elif trick==Feint.BLUFF:
				p = Feint.bluff(self)
			elif answer==Tactics.HESITATE and phase>Steel.WIND:
				var check := sin(PI*clampf((phase-Steel.WIND)/CHECK_BEAT,0,1))
				p.lid -= 0.54*check
				p.dip -= 0.126*check
				p.lean *= 1.0-0.36*check
			elif answer==Tactics.SINGLE:
				p.lift += 0.135*sin(PI*u)
				p.stare = 0.81*sin(PI*u)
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
			if buckler.raised:
				p.lean -= guard*0.135*sin(PI*smoothstep(0,1.53,phase))
				p.gaze -= guard*0.09
				shield = 1.17
		"bash","topple":
			p = start.toward(recoil,smoothstep(0,buckler.RECOVER,phase) if mode=="topple" else 0.0)
			buckler.perform(self,p)
			shield = 1.0
		"toy":
			p = start.toward(start,0)
			var follow := smoothstep(0,0.27,phase)
			p.gaze = lerpf(p.gaze,0.198*toy_x(),follow)
			p.lean += 0.162*toy_x()*follow
			p.squash += 0.081*follow
			p.stare = lerpf(p.stare,1,follow)
			p.glare *= 1.0-follow
			p.dip -= 0.27*follow
			if sent_back:
				var kick := sin(PI*clampf((phase-0.18)/0.45,0,1))
				if cheeky:
					p.gaze = -0.18+0.36*kick
					if not record.data.calm:
						p.rise += 0.225*kick
						p.roll += 0.81*kick
				p.glare = 1
				p.stare = 0
				p.lid = 0.54
				p.lean -= 0.27*kick
				p.rise += 0.18*kick
		"miss","hit","escape","guarded":
			var side := 1.0 if start.twist>=0 else -1.0
			var target := Motion.recoil(side,false,false)
			target.stare = 0.0
			target.glare = 1.0
			target.squash = 0.0
			target.dip = -0.972
			if mode=="miss" and aimed() and not boxing and not buckler.missed:
				var sweep := 1.0-pow(1.0-clampf(phase/PASS,0,1),2)
				var follow := Motion.follow_through(start,direction(),x,sweep)
				p = follow.toward(target,smoothstep(PASS,SETTLE,phase))
			else:
				p = start.toward(target,smoothstep(0,SETTLE,phase))
			var pulse := sin(PI*clampf(phase/0.36,0,1))
			if mode=="hit":
				p.rise += 0.18*pulse
				p.squash += 0.135*pulse
				p.lid *= 1.0-0.945*pulse
				if not mixed: p.lean -= 0.153*side*pulse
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
			if mixed and not record.data.calm:
				if tactics.surrendered or tactics.blob>=10:
					p.rise += absf(sin(TAU*phase/0.72))*0.27*(1-stow)
					p.lean += 0.18*sin(TAU*phase/0.72)*(1-stow)
				else:
					p.squash += 0.36*sin(PI*clampf(phase/1.53,0,1))
			p.glare = 1.0-smoothstep(1.08,1.89,phase)
			if tactics.you>=Tactics.GOAL:
				p.dip += 0.135*sin(phase*27)*(1.0-stow)
				p.gaze = 0.09*side*(1.0-stow)
				p.glare *= 1.0-sin(PI*clampf(phase/1.26,0,1))
			else:
				p.dip -= 0.54*sin(PI*clampf(phase/0.81,0,1))
				p.squash -= 0.09*sin(PI*clampf(phase/1.08,0,1))
			p.gaze += reset*0.054*sin(clock*2.7)
	if boxing:
		p.shift = 0
		p.rise = 0 if mode!="hit" else 0.18*sin(PI*clampf(phase/0.36,0,1))
		if mode not in ["toy","hit"]:
			p.squash = 0
			p.lean = 0
		gloves.pose(self,p)
	wink = Feint.react(p,phase,took_bait,record.data.calm) if mode=="brace" and trick!=Feint.NONE else 0.0
	current = p
	apply_pose(p,shield,stow,reset)
	if pastime:
		if (record.tea() or training_visit()) and reset>0:
			_book_pose(1.35,0,0)
			place_book(1.0)
		pastime.place(rig,record.tea() and not training_visit(),has_cup(),reset,reset,record.data.bet,clock)
		if mode=="result" and training_visit(): gloves.training(self,reset)
		# Bring the first cup into the room only after the sword goes away.
		if tactics.over() and record.data.victories+record.data.losses==1:
			var slide := smoothstep(1.08,1.71,phase) if mode=="result" else 0.0
			pastime.mug.position.x += (1-slide)*(3+screen.x/(81*unit))
			pastime.shadow.position.x = pastime.mug.position.x

func has_cup() -> bool:
	return record.data.victories+record.data.losses>0

func place_book(amount: float):
	rig.book.position.x -= 0.54*amount
	rig.book_shadow.position.x = rig.book.position.x

func apply_pose(p: Motion.Pose, shield: float, stow: float, reset: float):
	if mixed and mode=="hit" and not record.data.calm:
		var snap := sin(PI*clampf(phase/0.36,0,1))
		p.lean += 0.207*push.x*snap
		p.shift += 0.117*push.x*snap
		p.rise += 0.09*push.y*snap
		p.squash -= 0.072*push.y*snap
	var grin := Attitude.act(self,p) if mixed or practice_return else 0.0
	var breathe := sin(clock*2.07)*0.013*reset
	var height := 1.0-p.squash+breathe
	var wide := 1.0+p.squash*0.54
	var origin := Vector3(x+p.shift,p.rise,p.depth)
	var body := Basis(Vector3.RIGHT*wide,Vector3(p.lean,height,0),Vector3.BACK*wide)
	rig.actor.transform = Transform3D(body,origin)
	rig.base_shadow.position = Vector3(origin.x,0.006,p.depth)
	var spread := wide*(1.0-0.27*p.rise)
	rig.base_shadow.scale = Vector3(spread,1,spread)
	var eyes_y := -0.054*reset
	if mode=="toy": eyes_y = -0.207*smoothstep(0,0.27,phase)
	elif clock-toy_end<0.27: eyes_y = -0.207*(1-smoothstep(0,0.27,clock-toy_end))
	rig.expression(Vector2(p.gaze,eyes_y),p.lid,p.glare,p.stare,wink,grin)
	_book_pose(1.35,reset,breathe)
	place_book(1.0-smoothstep(0.0,0.45,reset))
	rig.shoulder.position = origin+Vector3(p.lean*0.51,p.lift*height,0)
	rig.shoulder.rotation.y = p.twist
	rig.fist.position = Vector3(0,0,Motion.ARM*wide)
	rig.sword.rotation = Vector3(p.dip,p.yaw-p.twist,p.roll)
	rig.fist.visible = not ranged and not practice_return and not boxing and stow<1.0 and not (mode=="result" and ended_boxing)
	if trick==Feint.DRAW and mode=="brace" and phase<Feint.RESET:
		# The glove stays tucked until the blade vanishes.
		var draw := smoothstep(0.0,0.36,phase)*(1-smoothstep(0.63,0.90,phase))
		rig.fist.visible = draw>0.01
		rig.shoulder.rotation.y = -0.54*gloves.hand
		rig.sword.rotation = Vector3(-0.81,-0.45*gloves.hand,1.35+gloves.hand*0.63*draw)
		rig.fist.scale = Vector3.ONE*maxf(0.01,draw)
	elif stowing_sword and mode=="brace" and phase<0.18 and cut==0:
		var tuck := smoothstep(0,0.18,phase)
		rig.fist.visible = true
		rig.shoulder.rotation.y = start.twist+signf(start.twist)*0.9*tuck
		rig.sword.rotation = Vector3(start.dip+0.63*tuck,start.yaw-start.twist,start.roll)
		rig.fist.scale = Vector3.ONE*maxf(0.01,1-tuck)
	elif drawing_sword and mode=="hop" and cut==0:
		rig.fist.scale = Vector3.ONE*maxf(0.01,smoothstep(0,0.18,phase))
	elif drawing_sword and mode=="brace" and cut==0 and plan.hop!=0:
		rig.fist.scale = Vector3.ONE*maxf(0.01,smoothstep(0,0.18,phase))
	else: rig.fist.scale = Vector3.ONE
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
	if mode in ["bash","topple"]:
		buckler.place(self)
	elif disc.visible:
		var radius := RIM*shield
		var cheek := guard*0.477
		if mixed and not practice_feints:
			# Tuck the inner rim past his centre line even when he leans.
			cheek = p.lean*0.90+guard*0.324
		var pos := origin+Vector3(cheek+guard*0.36*(1-shield),0.90*height,1.08)
		disc.transform = Transform3D(camera.basis.scaled(Vector3.ONE*radius),pos)
	hud.queue_redraw()

func screen_point(along: float) -> Vector2:
	# Project the line through the visible guard and tip for all eight cuts.
	if mode in ["cut","miss"] and not boxing and not ranged and aimed():
		var fraction := (along-Motion.GUARD)/(Model.LENGTH-Motion.GUARD)
		return camera.unproject_position(rig.sword.to_global(Vector3(0,Model.TIP.y*fraction,along)))
	return super.screen_point(along)

func can_unlock() -> bool:
	return Memory.TOY not in record.data.skills and record.points()>0

func toy_button(in_pause := false) -> Rect2:
	var y := 99 if in_pause else 112
	return Rect2(screen/2+Vector2(-117,y-24)*unit,Vector2(234,48)*unit)

func toy_x() -> float:
	if sent_back:
		var kick := 1.1 if rebound else -0.9
		return -1+0.9*smoothstep(0,0.36,phase)+kick*smoothstep(0.36,0.81,phase)
	return lerpf(-1,1,smoothstep(0,lure,phase))*(-1 if bouncing else 1)

func draw_offer(in_pause := false):
	var rect := toy_button(in_pause)
	toy_style.set_corner_radius_all(roundi(24*unit))
	toy_style.bg_color = Color("f1c37c")
	var text := "Throw toy"
	if mixed:
		text = "Distract the guard" if mode=="reply" else ("Stop the punch" if boxing else "Break the combo")
		if plan.has("heavy"): text = "Stop the heavy"
		if wary:
			text = "Fake him out" if tricks.ready(self,Memory.DECOY) else ("Use Rebound" if Memory.REBOUND in record.data.skills else "He’ll kick it!")
			if Memory.REBOUND not in record.data.skills:
				toy_style.bg_color = Color("efad87")
	hud.draw_style_box(toy_style,rect)
	if can_unlock(): text = "Unlock toy · 1 point" if in_pause else "Unlock & toss · 1 pt"
	pastime.duck(hud,rect.get_center()-Vector2(90*unit,0),unit*0.63,0)
	label(rect.get_center()+Vector2(14*unit,0),text,Model.INK,17)

func remark(bet: int) -> String:
	if mixed:
		if record.data.rush_side and not bet and record.data.last=="lost": return "Try rushing me again."
		if record.data.last=="yield": return "Truce over?"
		if record.data.last=="close": return "One more. Right now."
		if record.data.run>=2: return "Still here? I like that."
		if record.data.ducks>=2 and record.data.tricked: return "I know that squeak."
		if record.data.streak>=3: return "I've been practising."
		if record.data.last=="lost" and not bet: return "You got lucky last time."
	match bet:
		-1: return "Left again?"
		1: return "Right again?"
		Tactics.HESITATE,Tactics.SWEEP,Tactics.CHOP: return "Ready?"
		Tactics.SINGLE: return "You keep breaking my pairs."
	return "First to 10 · Block, then tap him" if mixed else "First to 10"

func entry_cue() -> float:
	if mode!="reading" or not mixed or practice_feints: return 0.0
	var left := entry_cue_until-clock
	if left>0: return smoothstep(0.0,0.54,left)
	var m := record.data
	if m.victories+m.losses+m.touches+m.blocks>0: return 0.0
	return smoothstep(3.6,4.14,phase)*(1.0-smoothstep(7.2,7.74,phase))

func draw_hud():
	if scraps.page!="":
		scraps.draw(self)
		return
	if paused:
		if mixed:
			scraps.pause_menu(self)
			return
		super.draw_hud()
		var stats := "Wins  %d  ·  Losses  %d  ·  Hits  %d" % [record.data.victories,record.data.losses,record.data.touches]
		label(screen/2-Vector2(0,153*unit),stats,Model.INK,16)
		if can_unlock(): draw_offer(true)
		else:
			var note := "%d / 10 hits toward a point" % (record.data.touches%10)
			if Memory.TOY in record.data.skills:
				note = "Throw the toy after a regular block"
				if toy_cooldown>0: note = "Toy ready in %d s" % ceili(toy_cooldown)
			label(screen/2+Vector2(0,99*unit),note,TEAL,16)
		var status := "%d skill points" % record.points() if record.points()!=1 else "1 skill point"
		if not record.warning.is_empty(): status = record.warning
		elif record.prefix.is_empty(): status += "  ·  Practice only"
		label(screen/2+Vector2(0,144*unit),status,RUST,15)
		return
	if mode=="reading":
		if mixed:
			challenges.relax(self)
			var invite := entry_cue()
			if invite>0:
				label(screen/2+Vector2.DOWN*108*unit,"Poke him to start a duel",Color(TEAL,invite),18)
			var return_gag: int = record.data.souvenir
			if record.data.tricked: return_gag = 5
			elif return_gag!=8:
				if record.data.bet in [-1,1]: return_gag = 4
				elif training_visit() and record.data.streak<3: return_gag = -1
			if record.data.last=="yield": return_gag = 7
			if return_gag in range(scraps.TITLES.size()) or record.data.streak>=3: scraps.visit(self,return_gag)
		# A short aside on arrival. Let the quiet room go quiet again.
		if (record.data.bet or record.data.last in ["close","lost","yield"] or record.data.run>=2) and phase<4.5:
			var fade := 1.0-smoothstep(3.6,4.5,phase)
			label(screen/2-Vector2(0,(117 if record.data.souvenir==8 else 99)*unit),remark(record.data.bet),Color(Model.INK,fade),18)
		return
	if mixed and tactics.you==9 and tactics.blob==9 and not decider and mode in ["hit","miss"] and phase>=SETTLE:
		scraps.deciding_point(self)
		return
	if mixed: Attitude.sweat(self)
	if mode=="brace" and trick==Feint.BLUFF and plan.get("bluff",-1)==1: Feint.flag(self)
	if not ranged: draw_trail()
	if mixed: Player.draw(self)
	if not record.data.calm and (not ranged or mode=="hit"): foreground()
	# A vertical miss can pass behind both messages on a tall screen.
	var vertical_miss: bool = mode=="miss" and not ranged and not boxing and not buckler.missed and not record.data.calm and direction().x==0
	if mixed:
		if mode=="notice" and visit>0:
			scraps.tally(self,78+safe_top/unit)
		if mode=="result":
			challenges.celebrate(self)
			scraps.tally(self,78+safe_top/unit,true)
			if tactics.you==10 or tactics.surrendered:
				scraps.visit(self,7)
			elif phase<1.62:
				scraps.victory_sign(self)
		if mode=="hit" and record.data.skills.size()<Memory.MAX_SKILLS:
			var value: int = record.data.touches%10
			label(Vector2(screen.x/2,safe_top+78*unit),scraps.goal(self),TEAL,15)
			for i in 10:
				var pip := Vector2(screen.x/2+(i-4.5)*12*unit,safe_top+93*unit)
				hud.draw_circle(pip,4*unit,Model.BRASS if i<value or value==0 else Color("e4d7c7"),true,-1,true)
		if mode=="miss" and not slow and tactics.misses==2:
			var tip := Vector2(screen.x/2,safe_top+78*unit)
			if vertical_miss: scraps.backing(self,tip,252,27)
			label(tip,"Try Slower play in the … menu",RUST,15)
	var mid := screen.x/2
	var bar := Vector2(mid,safe_top+33*unit)
	var steel_clash: bool = mixed and mode=="block" and not boxing and not ranged and phase<RECOVER and not record.data.calm
	if steel_clash: scraps.backing(self,bar,207,45)
	if mixed: room.ribbon(self)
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
		if scored and mixed:
			var offset := 0.0 if record.data.calm else 9.0*pulse
			var bonus := "+2" if not player and plan.has("heavy") else "+1"
			label(bar+Vector2((117-offset)*side,0)*unit,bonus,ink,18)
	var hint := ""
	var help := tactics.rival.guides(self)
	var color := Model.INK
	if mode in ["brace","cut"] and (plan.has("chain") or plan.has("heavy")):
		draw_attack_cue(bar)
	match mode:
		"notice": hint = remark(greeting)
		"brace","cut":
			# Name the gesture when the target accepts it, in sync with the guide.
			if mixed and record.data.blocks==0 and trick==Feint.NONE and (mode=="brace" or phase<OPEN):
				hint = "Watch the glove" if boxing else "Watch the sword"
			if cut>0 or plan.get("rush",false): hint = "Again!"
			elif plan.get("counter",false): hint = "He counters!"
			if help and mode=="cut" and phase>=OPEN:
				if boxing: hint = gloves.HELP[gloves.punch]
				elif record.data.assist or tactics.blocks<3 or tactics.misses>0 or plan.easy: hint = "Swipe across the blade"
			if tactics.rival.arrows(self) and boxing and mode=="cut" and phase>=OPEN:
				gloves.guide(self)
			elif tactics.rival.arrows(self) and not boxing and not ranged and mixed and mode=="cut" and phase>=OPEN:
				var center := steel.edge[0].lerp(steel.edge[1],0.54)
				var normal := steel.edge[0].direction_to(steel.edge[1]).orthogonal()
				for side in [-1,1]:
					var arrow: Vector2 = center+side*normal*27*unit
					for tip in [-1,1]:
						hud.draw_line(arrow,arrow+(-side*normal+normal.orthogonal()*tip)*8*unit,TEAL,3*unit,true)
			if feedback!="" and feedback_until>clock: hint = feedback
			if tempo.live(self):
				hint = "Strike first!"
				if help:
					tempo.guide(self)
					hint = "Swipe in to strike first!"
					if record.data.rush_side: hint = "Swipe in from the left!" if record.data.rush_side>0 else "Swipe in from the right!"
			if mixed and offer_toy(): draw_offer()
			elif mixed and mode=="brace" and (boxing or cut>0) and not feinting() and toy_cooldown>0:
				label(Vector2(mid,safe_top+(105 if plan.has("chain") else 78)*unit),"Duck in %d s" % ceili(toy_cooldown),TEAL,15)
			if not ranged and mode=="cut" and wrong_axis==Vector2.ZERO and phase>=PERFECT-(0.09 if not boxing and tricks.ready(self,Memory.MASTER) else 0.0):
				var tip := gloves.center-Vector2.UP*gloves.radius if boxing else visible_tip()
				for i in 4:
					var ray := Vector2.from_angle(PI*i/2)*unit
					hud.draw_line(tip+ray*3,tip+ray*12,Color("b26b27"),2.7*unit,true)
		"block","hop":
			if more: hint = "Again!"
			elif perfect: hint = "Perfect!"
			elif mode=="block" and mixed: hint = "Blocked!"
			if tempo.ready and not ranged:
				if tactics.rival.level==6 and mode=="block":
					# Read the outcome before the next opportunity. A correction
					# still leaves another cut, even with a rush banked.
					hint += " · Rush ready"
				else: hint = "Rush ready · Watch for arrows" if help else "Rush ready"
		"reply":
			color = TEAL
			hint = "Tap the open side!" if guard else ("Perfect! Tap him!" if perfect else "Tap him!")
			if mixed and not guard and record.data.touches==0:
				hint = "Tap him now to score!"
				var target := camera.unproject_position(rig.actor.to_global(Vector3(0,0.72,0.72)))
				var radius := 15.0 if record.data.calm else lerpf(27,15,smoothstep(0,0.36,phase))
				hud.draw_arc(target,radius*unit,0,TAU,36,Model.IVORY,2.7*unit,true)
				hud.draw_circle(target,4.5*unit,Model.BRASS,true)
			if buckler.raised: hint = "Tap the gap or wait for his bash"
			if guard and baited: hint = "Fooled him! Tap the gap"
			if guard and tricks.ready(self,Memory.BREAK): hint = "Swipe the shield or tap the gap"
			elif boxing and tricks.ready(self,Memory.SLAP): hint = "Swipe in or tap him!"
			if not help: hint = "Perfect!" if perfect else "Your turn"
			if offer_toy(): draw_offer()
		"toy":
			hint = "He's distracted! Tap him!"
			if bouncing: hint = "It came back! Tap him!"
			if sent_back: hint = "Wait for the rebound!" if rebound else ("He knows that trick!" if cheeky else "He kicked it away!")
			color = RUST if sent_back else TEAL
			var at := screen/2+Vector2(135*toy_x(),99)*unit
			var bounce := 9.0*absf(sin(phase*13.5))
			if sent_back: bounce += 45*sin(PI*smoothstep(0.36,0.81,phase))
			if record.data.calm: bounce = 0
			hud.draw_set_transform(at+Vector2(0,18*unit),0,Vector2(1,0.18))
			hud.draw_circle(Vector2.ZERO,24*unit,Color("69401d36"),true,-1,true)
			hud.draw_set_transform(Vector2.ZERO)
			pastime.duck(hud,at-Vector2(0,bounce*unit),unit,0 if record.data.calm else phase,bouncing)
			var soon := 1.0-clampf(phase/lure,0,1)
			var bar_at := screen/2+Vector2(-90,135)*unit
			hud.draw_line(bar_at,bar_at+Vector2.RIGHT*180*unit,Color("d6c8b6"),4.5*unit,true)
			hud.draw_line(bar_at,bar_at+Vector2.RIGHT*180*unit*soon,color,4.5*unit,true)
		"bash","topple": hint = buckler.draw(self)
		"taunt": hint = "He's showing off!"
		"guarded":
			hint = "He read your rush!" if tempo.predicted else "He saw that coming!"
			if mixed and guard and not tempo.predicted: hint = "He covered your left!" if guard<0 else "He covered your right!"
		"hit":
			color = TEAL
			hint = "Fooled him!" if mixed and guard and not record.data.tricked else "Got him!"
			if record.data.touches%10==0 and record.data.skills.size()<Memory.MAX_SKILLS: hint = "+1 skill point!"
		"miss":
			color = RUST
			hint = "Heavy hit!  +2" if plan.has("heavy") else "He got you!"
		"escape": hint = "He recovered!"
		"result":
			color = TEAL if tactics.you>=Tactics.GOAL else RUST
			hint = "You win!" if tactics.you>=Tactics.GOAL else "He wins!"
			if tactics.surrendered: hint = "You surrendered"
			if tactics.you==Tactics.GOAL and record.data.touches%10==0 and record.data.skills.size()<Memory.MAX_SKILLS:
				hint += "   +1 skill point"
	if tempo.surprise and mode=="hit": hint = "Beat him to it!"
	if ranged:
		var water_hint := shot.draw(self)
		if water_hint!="" or mode in ["brace","cut"]: hint = water_hint
		shot.dripping(self)
	elif practice_return and mode=="ready":
		hint = "Tap him for another throw"
	if clock-toy_end<0.27:
		var u := (clock-toy_end)/0.27
		var away := -1 if travel_back else 1
		var to := (screen.x/2+36*unit)*away
		var run := lerpf(135*exit_x*unit,to,u*u)
		pastime.duck(hud,screen/2+Vector2(run,99*unit),unit,clock,travel_back)
	if tricks.until>clock and mode in ["hit","escape","reply","block","toy"]:
		if mode=="escape": hint = "Emergency guard · Safe!"
		elif mode=="hit": hint = tricks.callout+"!"
		elif mode=="reply" and not guard: hint = tricks.callout+" · Tap him!"
	if hint!="":
		var line := Vector2(mid,minf(screen.y-safe_bottom-26*unit,screen.y/2+216*unit))
		if steel_clash:
			var px := maxi(12,roundi(18*unit))
			var span := ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			scraps.backing(self,line,maxf(99,span/unit+27),36)
		elif vertical_miss: scraps.backing(self,line,180 if plan.has("heavy") else 135,36)
		label(line,hint,color,22 if mode=="result" else 18)
	if mode!="block" or phase<RECOVER: draw_contact(not ranged and not boxing and not record.data.calm)
	if mixed:
		scraps.notice(self)

func draw_attack_cue(bar: Vector2):
	var heavy := plan.has("heavy")
	var at := bar+Vector2.DOWN*45*unit
	var count: int = plan.cuts.size()
	var ink := RUST if heavy else Model.INK
	var width := 144 if heavy else 81+count*14
	scraps.backing(self,at,width,27)
	label(at+Vector2.RIGHT*(14 if heavy else 7*count)*unit,"Heavy · 2 pts" if heavy else "Combo",ink,15)
	var u := 1.0 if mode=="cut" or record.data.calm else smoothstep(0,wind*0.54,phase)
	# Repeat the mark beside his silhouette during anticipation so the
	# player can keep watching the weapon. Never cover the live blade.
	if mode=="brace" and cut==0 and not feinting():
		var pos := camera.unproject_position(rig.actor.to_global(Vector3(0,0.99,0)))
		var amount := 1.0 if record.data.calm else sin(PI*clampf(phase/wind,0,1))
		for side in [-1,1]:
			var burst := pos+Vector2(side*(69+9*amount),-21)*unit
			for i in (2 if heavy else 3):
				var mark := burst+Vector2(side*i*8,0)*unit
				var tone := Color(RUST if heavy else TEAL,amount)
				if heavy:
					hud.draw_line(mark+Vector2(0,-8)*unit,mark+Vector2(-side*5,0)*unit,tone,3*unit,true)
					hud.draw_line(mark+Vector2(0,8)*unit,mark+Vector2(-side*5,0)*unit,tone,3*unit,true)
				else:
					var slash := Vector2(4,-9)*unit
					hud.draw_line(mark-slash,mark+slash,tone,3*unit,true)
	if heavy:
		var center := at-Vector2.RIGHT*48*unit
		for i in 2:
			hud.draw_arc(center,unit*(6+i*(3+3*(1-u))),0,TAU,32,RUST,2*unit,true)
	else:
		for i in count:
			var dash := at+Vector2(-width*0.5+18+i*14,0)*unit
			var edge := Vector2(3,-6)*unit
			var tone := TEAL if i<cut else (RUST if i==cut else Model.INK)
			var reveal := clampf(u*count-i,0,1) if cut==0 else 1.0
			hud.draw_line(dash-edge,dash+edge,Color(tone,0.27+0.73*reveal),4*unit,true)

func visible_tip() -> Vector2:
	return camera.unproject_position(rig.sword.to_global(Model.TIP))

func draw_trail():
	if mode=="cut" and not record.data.calm:
		for i in range(1,trail.size()):
			var fade := float(i)/trail.size()
			hud.draw_line(trail[i-1],trail[i],Color(0.22,0.42,0.52,0.48*fade),unit*(1+3*fade),true)

# Effects use the actual hit position, never feed back into picking or timing.
func foreground():
	if mode=="hit" and phase<0.27:
		var at := screen/2+last_poke*unit
		hud.draw_arc(at,(9+phase*216)*unit,0,TAU,36,Color(Model.BRASS,1-phase/0.27),4*unit,true)
	if mode=="block":
		var u := clampf(phase/(gloves.RECOVER if boxing else RECOVER),0,1)
		if boxing and phase>0.18:
			var pop := camera.unproject_position(rig.actor.to_global(Vector3(gloves.hand*0.42,1.08,0.81)))
			for side in [-1,0,1]:
				var dir := Vector2.from_angle(-PI/2+0.81*side)*unit
				hud.draw_line(pop+dir*27,pop+dir*(27+54*(1-u)),RUST,4*unit,true)
		var ring := 18+(54 if boxing else 90)*(1.0-pow(1.0-u,3))
		for i in 2:
			var radius := (ring-12*i)*unit
			var ink := Color("bf762d") if i==0 else Model.IVORY
			hud.draw_arc(anchor,radius,0,TAU,72,Color(ink,1-u),unit*(5-3*u),true)
		for i in 12:
			var ray := Vector2.from_angle(TAU*i/12+0.27)*unit
			if boxing and i%2!=0: continue
			var tail := anchor+ray*ring
			hud.draw_line(tail,tail+ray*(27 if boxing else (45 if i%3 else 81))*(1-u),Color(Model.BRASS,1-u),3*unit,true)
	elif mode=="miss" and phase<PASS:
		var point := screen/2+contact*unit
		var u := phase/PASS
		var fade := 1.0-smoothstep(0.18,1,u)
		if boxing or buckler.missed:
			hud.draw_arc(point,(45+u*126)*unit,0,TAU,54,Color(RUST,fade),18*unit,true)
			return
		var axis := direction().normalized()
		var across := Vector2(-axis.y,axis.x)
		if axis.x<0: across = -across
		# Span the viewport along the actual cut, including on rotation.
		var length := 1.0/maxf(absf(axis.x)/screen.x,absf(axis.y)/screen.y)
		var extent := length*0.6
		if axis.x==0: extent = screen.y/2-(63+absf(contact.y))*unit
		var front := lerpf(0.0,extent,smoothstep(0,0.36,u))
		var back := lerpf(-extent,front,smoothstep(0.12,1,u))
		var tip := point+axis*front+across*(0.09*front-0.27*front*front/length)
		hud.draw_set_transform(tip,0,Vector2.ONE)
		for layer in 3:
			var tint: Color = [Color("874128"),Color("f6ac58"),Model.IVORY][layer]
			var width: float = [19.8,16.2,9.0][layer]*unit*fade
			if front-back>1 and width>0.09:
				hud.draw_colored_polygon(miss_outline(axis,across,length,back,front,width),Color(tint,fade))
		hud.draw_set_transform(Vector2.ZERO)

# Use one point at each tip. During the last few frames the whole slash
# can shrink to a few pixels. Subdividing that sliver 36 times loses the
# separation between vertices on high-resolution landscape viewports.
static func miss_outline(axis: Vector2,across: Vector2,length: float,back: float,front: float,width: float) -> PackedVector2Array:
	var ribbon := PackedVector2Array()
	var steps := clampi(ceili((front-back)/4.5),3,36)
	for i in 2*steps:
		var t := float(i if i<=steps else 2*steps-i)/steps
		# Evaluate the same parabola relative to its front tip.
		var dx := (back-front)*(1-t)
		var y := dx*(0.09-0.27*(dx+2*front)/length)
		var offset := width*sin(PI*t)
		ribbon.append(axis*dx+across*(y-offset if i<=steps else y+offset))
	return ribbon
