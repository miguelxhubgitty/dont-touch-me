extends RefCounted
## One opponent per match. Only completed actions are evidence. Read the
## evidence when choosing the next attack, never while resolving a gesture.
const NAMES := ["Annoyed","Determined","Mischievous","Calculating","Ruthless","Nemesis"]
const BAND := 18
const HEAVIES := [0,0,1,2,3,4]
const MAX_CUTS := [2,2,3,3,4,5]
var pace := 1.0
var heavy_count := 0
var hold_heavy := false
var last_heavy := -9
var last_extended := -9
var mistakes := 0
var level := 0
var stage := 0
var fatigue := false
var samples := 0
var consistent := 0
var last_time := -1.0
var perfects := 0
var last_fake := -9
var last_chain := -9
var last_catch := -9
var last_bash := -9
var last_pair := -9
var pressure := 0
var fast_replies := 0
var shield_reads := 0
var toys := 0
var remembered := 0
var next_pose := 0
var crossed: Array[PackedVector2Array] = []
var jab_turn := -9
var last_read := -9

# One sample per completed sword defense. A correction is legal. Repeating
# the same pair of crossing strokes gives him a reason to try a tap-only jab.
func sword_defense(first: Vector2, last: Vector2):
	if level!=6: return
	if crossed.size()==3: crossed.pop_front()
	var pair := PackedVector2Array()
	if absf(first.cross(last))>=0.90:
		pair.append(first)
		pair.append(last)
	crossed.append(pair)

func repeated_pair() -> bool:
	for i in crossed.size():
		var a := crossed[i]
		if a.is_empty(): continue
		for j in i:
			var b := crossed[j]
			if b.is_empty(): continue
			# Both strokes must match, in either order or direction. A player
			# who changes the second angle is already adapting.
			for k in 2:
				if absf(a[0].dot(b[k]))>=0.95 and absf(a[1].dot(b[1-k]))>=0.95:
					return true
	return false

func tier(m) -> int:
	return clampi(floori(m.proficiency/float(BAND)),0,5)

func start(m):
	level = 1+tier(m)
	pace = 1.0+0.06*(level-1)
	fast_replies = clampi(m.eager,0,3)
	shield_reads = clampi(m.bypass,0,3)
	toys = clampi(m.lures,0,3)
	remembered = clampi(m.rhythm,0,3)
	next_pose = (m.victories+m.losses)%3

func save(m):
	if not level: return
	m.eager = fast_replies
	m.bypass = shield_reads
	m.lures = toys
	m.rhythm = remembered

func parry(time: float, perfect: bool):
	if not level: return
	if last_time>=0 and absf(last_time-time)<=0.108: consistent += 1
	last_time = time
	samples += 1
	perfects = mini(3,perfects+1) if perfect else maxi(0,perfects-1)
	remembered = mini(3,remembered+1) if time<0.63 else maxi(0,remembered-1)

func outcome(d,result: String):
	if not level: return
	if d.mode=="reply":
		fast_replies = clampi(fast_replies+(1 if result=="hit" and d.phase<=0.36 else -1),0,3)
		if d.guard: shield_reads = clampi(shield_reads+(1 if result=="hit" else -1),0,3)
	if d.mode=="toy":
		toys = clampi(toys+(1 if result=="hit" else -1),0,3)
	elif result=="hit" and d.exchanges%9==0: toys = maxi(0,toys-1)
	if result=="miss":
		crossed.clear()
		mistakes += 1
		perfects = 0
		last_time = -1
		remembered = maxi(0,remembered-1)
	var t = d.tactics
	if not t.over() or t.surrendered: return
	# Keep the level fixed until the next match. A win alone is enough to
	# progress slowly. Consistent defense can accelerate it by one band at most.
	var accurate: bool = samples>=6 and 100*samples>=72*(samples+mistakes)
	var steady := samples>=6 and consistent*2>=samples-1
	var growth := 9 if t.you>=t.GOAL else -9
	if accurate: growth += 5
	if steady: growth += 4
	d.record.data.proficiency = clampi(d.record.data.proficiency+growth,0,99)

func guides(d) -> bool:
	return level<3 or d.record.data.assist or d.tactics.misses>0 or d.tactics.relief()

func arrows(d) -> bool:
	return level==3 or guides(d)

func escalate(t):
	var high := maxi(t.you,t.blob)
	stage = 4 if mini(t.you,t.blob)==9 else (3 if high>=8 else (2 if high>=6 else int(high>=3)))
	pressure = mini(level,2+stage+int(level==6)) if not t.relief() else 0

func choose_range(t,turn: int) -> int:
	# -1 keeps the original range planner. An experienced opponent can
	# spend a sword slot on pressure, but cannot chain counters forever.
	if level<2 or turn<=1: return -1
	var room: bool = turn-last_catch>=3 and t.previous_range!=t.CLOSE
	if room and t.last_outcome=="guarded" and pressure>=2:
		last_catch = turn
		t.counter = true
		return t.CLOSE
	if not pressure or t.previous_range!=t.SWORD: return -1
	if t.gloves==0: return t.CLOSE
	if t.throws==0 and turn>=5: return t.FAR
	# One full sword exchange between gloves is enough for him to see two
	# corrections in a combo. Still leave two whole turns between fakes.
	if level==6 and turn-last_fake>=3 and turn-t.last_close>=2 and repeated_pair():
		crossed.clear()
		jab_turn = turn
		last_fake = turn
		t.next_trick = turn+2
		return t.CLOSE
	# A player repeatedly perfecting the opening cut can break an entire
	# sword combo. Change range before committing to another one.
	if pressure>=3 and turn-t.last_close>=3 and perfects>=2:
		perfects = 0
		return t.CLOSE
	if pressure>=3 and turn-t.last_close>=3 and (shield_reads>=2 or t.hunch() in [t.SWEEP,t.CHOP]):
		shield_reads = maxi(0,shield_reads-2)
		return t.CLOSE
	if pressure>=4 and turn-t.last_throw>=5 and t.throws>0 and not t.last_return and (toys>=2 or t.last_close_hit or perfects>=2):
		toys = maxi(0,toys-2)
		return t.FAR
	if pressure>=4 and turn-t.last_close>=4 and (stage>=3 or t.recent_hits>=2): return t.CLOSE
	return -1

# Take an occasional sword turn for a learned answer. Replace a scheduled
# move, never append another attack to a heavy or an extended combination.
func read_sword(d) -> bool:
	var t = d.tactics
	var a: Dictionary = d.plan
	var turn: int = d.exchanges
	if level!=6 or not pressure or a.easy or a.answer or turn<4: return false
	if turn<t.next_trick or turn-last_read<(2 if t.close_match() else 4): return false
	var early: bool = remembered>=2 or d.early_swings>=2
	var steady: bool = d.parry_run>=3 or fast_replies>=2 or perfects>=2
	var switch_ok: bool = steady and turn-last_chain>=3 and turn-t.last_close>=2
	if early and turn-last_fake>=3 and (not switch_ok or last_fake<=last_chain):
		a.fake = d.Feint.BLADE
		a.cuts.resize(1)
		remembered = 0
		d.early_swings = 0
		last_fake = turn
	elif switch_ok:
		a.finish = d.switch_punch()
		a.cuts.resize(mini(2,a.cuts.size()) if stage>=2 else 1)
		last_chain = turn
		fast_replies = 0
	else:
		return false
	a.hop = -1
	d.parry_run = 0
	last_read = turn
	t.next_trick = turn+2
	return true

# Reserve the lead before adding fakes, shields or a second weapon. Re-cueing
# an interrupted wind-up never spends a second charge.
func charge(d) -> bool:
	var a: Dictionary = d.plan
	if level<3 or heavy_count>=HEAVIES[level-1] or d.exchanges<3: return false
	if a.easy or a.answer!=0 or d.tactics.blob>=8 or d.exchanges-last_heavy<3: return false
	a.heavy = true
	if level==6:
		# Check an eager defender on the first charge. Change rhythm on the
		# next one. Store the decision so a re-cue never toggles the beat.
		hold_heavy = (remembered>=2 or d.early_swings>=2) if heavy_count==0 else not hold_heavy
		a.held = hold_heavy
	a.cuts.resize(1)
	a.hop = -1
	last_heavy = d.exchanges
	heavy_count += 1
	return true

# Book an occasional uninterrupted combination before a read or a heavy
# can spend the same sword turn. A committed answer still wins priority.
func reserve_chain(d) -> bool:
	if level<3 or d.plan.easy or d.plan.answer or d.exchanges<4: return false
	if d.tactics.blocks<2 or d.exchanges-last_extended<4: return false
	last_extended = d.exchanges
	var limit: int = MAX_CUTS[level-1]
	var count := mini(limit,3+int(stage>=2)+int(stage>=3))
	while d.plan.cuts.size()<count:
		var options: Array = d.tactics.leads.duplicate()
		var previous: int = d.plan.cuts.back()
		options.erase(d.Tactics.OPPOSITE[previous])
		for direction in d.plan.cuts: options.erase(direction)
		d.plan.cuts.append(options.pick_random())
	return true

func chain(d):
	var a: Dictionary = d.plan
	if not level or d.boxing or d.ranged or a.cuts.size()<2: return
	var limit: int = MAX_CUTS[level-1]
	if a.has("finish") or a.has("fake"): limit = 2
	if a.cuts.size()>limit: a.cuts.resize(limit)
	if a.hop>0: a.hop = 0
	a.chain = true

func prepare_pair(d):
	# A reliable defender can invite one extra live read, but never more
	# than three strikes on a weapon change. A perfect still breaks the sequence.
	var a: Dictionary = d.plan
	if pressure<3 or d.exchanges-last_pair<2 or a.cuts.size()!=1: return
	if d.exchanges<3 or (pressure<4 and stage<2): return
	if not (d.tactics.pressing() or stage>=2 or d.tactics.counter): return
	var first: int = a.cuts[0]
	if d.boxing:
		a.cuts.append(d.gloves.JAB if first!=d.gloves.JAB else d.gloves.HOOK)
	else:
		var second: int = d.Tactics.OPPOSITE[first]
		if pressure>=5 and last_pair>=0:
			# Turn through a different axis rather than always reversing.
			second = (first+2)%8
		a.cuts.append(second)
	last_pair = d.exchanges

func plan_attack(d):
	var t = d.tactics
	if level<2 or not pressure or d.practice_feints: return
	var a: Dictionary = d.plan
	var turn: int = d.exchanges
	if d.ranged:
		if pressure>=4 and turn-last_fake>=3 and (remembered>=2 or stage>=2):
			a.dummy_throw = true
			last_fake = turn
			remembered = maxi(0,remembered-2)
		return
	if d.boasting or a.has("counter"): return
	# Let a recent cheek prediction stand alone. The opposite side stays
	# open, and the player can still end the exchange with a clean perfect.
	if a.guard and t.close_match(): return
	if not d.boxing and a.has("finish"):
		prepare_pair(d)
		return
	if not d.boxing and not a.has("finish") and pressure>=4 and turn-last_bash>=4 and (shield_reads>=2 or fast_replies>=2):
		# Show the large shield on recovery. A covered tap now earns a
		# bash, but the gap, a perfect block and the player's tricks work.
		a.pressure_guard = true
		if not a.guard:
			a.guard = -t.covered_side if shield_reads>=2 else (signi(t.lean) if t.lean else t.covered_side)
		last_bash = turn
		fast_replies = 0
		shield_reads = 0
	if d.boxing and pressure>=3 and turn-last_fake>=3 and (stage>=2 or fast_replies>=2):
		a.fake = d.Feint.DRAW
		a.cuts = [d.switch_punch()]
		prepare_pair(d)
		d.stowing_sword = false
		fast_replies = 0
		last_fake = turn
		return
	if a.has("fake") and (pressure<3 or turn-last_fake<3 or d.boxing):
		last_fake = turn
		return
	if d.boxing:
		prepare_pair(d)
		return
	# Frustration can cost him the initiative. He tires visibly and leaves
	# a genuine opening even if he could otherwise make a prediction.
	if t.you-t.blob>=3 and turn%5==0 and not a.has("finish"):
		fatigue = true
		d.boasting = true
		a.erase("pressure_guard")
		a.erase("fake")
		a.cuts.resize(1)
		a.guard = 0
		a.answer = 0
		a.hop = -1
		return
	if a.guard:
		prepare_pair(d)
		return
	var due: bool = turn-last_fake>=3 and (turn>=t.next_trick or a.has("fake"))
	if pressure>=3 and due and (a.has("fake") or fast_replies>=2 or remembered>=2 or perfects>=2 or stage>=3):
		a.erase("fake")
		a.bluff = next_pose
		a.fake = d.Feint.BLUFF
		next_pose = (next_pose+1)%3
		# A dangerous fake can lead into a pair. Preserve an earned
		# perfect interruption, and never schedule a fourth strike.
		if pressure<4: a.cuts.resize(1)
		elif a.cuts.size()==1 and turn-last_chain>=3:
			a.finish = d.switch_punch()
			last_chain = turn
			prepare_pair(d)
		a.hop = -1
		a.answer = 0
		last_fake = turn
		t.next_trick = turn+2
		fast_replies = maxi(0,fast_replies-2)
		remembered = maxi(0,remembered-2)
		perfects = 0
	elif pressure>=4 and turn-last_chain>=3 and (stage>=2 or t.pressing()) and a.answer==0 and not a.has("fake"):
		a.cuts.resize(mini(2,a.cuts.size()) if pressure>=5 else 1)
		a.hop = -1
		a.finish = d.switch_punch()
		last_chain = turn
	elif pressure>=3 and turn>=t.next_trick and a.answer==0 and stage>=1:
		# Uneven preparation, never a shorter parry or reply window.
		a.hold = 0.18 if (turn+level)%2 else 0.36
	if stage==4 and pressure>=5 and not a.has("fake") and not a.has("finish") and a.cuts.size()==1:
		a.finish = d.switch_punch()
		a.hop = -1
