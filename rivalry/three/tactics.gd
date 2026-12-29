extends RefCounted
## Only the first cut is guaranteed to survive misses and perfect blocks.
const GOAL := 10
var rival := preload("opponent.gd").new()
const OPPOSITE := [1,0,3,2,7,6,5,4]
var you := 0
var blob := 0
var blocks := 0
var finished_pairs := 0
var misses := 0
var turns := 0
var repertoire: Array = []
var replies: Array[int] = []
# A cheek is -1 or 1. Only one prediction survives a visit.
const HESITATE := 2
const SINGLE := 3
const SWEEP := 4
const CHOP := 5
enum { SWORD, CLOSE, FAR }
var gestures: Array[int] = []
var gloves := 0
var throws := 0
var previous_range := -1
var last_close := -9
var last_throw := -9
var last_return := false
var last_close_hit := false
var recent_hits := 0
var last_stroke := 0
var counter := false
var catches := 0
var covered_side := 1
var next_change := 0
var last_outcome := ""
var real_turn := 0
var next_trick := 0
var known := 0
var lean := 0
var inherited := 0
var early: Array[bool] = []
var broken := 0
var last_pair := -1
var last_answer := -3
var leads := []
var previous_tail := -1
var next_combo := 3
var next_step := 2
var triple_due := true

func _init(previous_opening := -1, familiar := 0, bet := 0, pair_lead := -1):
	known = familiar
	inherited = bet
	last_pair = pair_lead
	# One horizontal, vertical and each diagonal axis in the first four.
	var first := [randi_range(0,1),randi_range(2,3),[4,7].pick_random(),[5,6].pick_random()]
	first.shuffle()
	if previous_opening<0:
		first.erase(1 if first.has(1) else 0)
		first.push_front(0)
	elif first[0]==previous_opening:
		first.push_back(first.pop_front())
	var rest := []
	for i in first: rest.append(OPPOSITE[i])
	rest.shuffle()
	leads = first+rest

var surrendered := false

func over() -> bool:
	return surrendered or you>=GOAL or blob>=GOAL

func close_match() -> bool:
	return rival.level==6 and mini(you,blob)>=GOAL-2 and not over()

func next_guess() -> int:
	# At match point the most recent pair of clear taps beats an older bet.
	# Keep this short read out of the next visit's saved hunch.
	if close_match() and replies.size()>=2 and replies[-1] and replies[-1]==replies[-2]:
		return replies[-1]
	return hunch()

func hunch() -> int:
	if inherited and not over(): return inherited
	if broken>=2: return SINGLE
	# Experienced rivals can act on three identical completed pokes. A
	# change of side, an ambiguous centre or a recovery turn still matters.
	if rival.level>=4 and rival.pressure>=3 and replies.size()==3 and replies[0] and replies.count(replies[0])==3:
		return replies[0]
	if replies.size()==4:
		for side in [-1,1]:
			if replies.count(side)>=3: return side
		# Alternation is a prediction, too. Do not promote an ambiguous
		# centre tap to a preference for one cheek on the next visit.
		if real_turn>0 and 0 not in replies and replies[0]==replies[2] and replies[1]==replies[3]:
			return replies[0]
	if gestures.size()==4:
		for axis in [SWEEP,CHOP]:
			if gestures.count(axis)>=3: return axis
	if early.size()==4 and early.count(true)>=3: return HESITATE
	if abs(lean)>=5: return signi(lean)
	return 0

func pressing() -> bool:
	return real_turn>0 and recent_hits>=2 and you>=blob

func relief() -> bool:
	return misses>=2 or (real_turn>0 and blob-you>=3)

func spend(answer: int):
	last_answer = turns
	next_trick = real_turn+(2 if rival.pressure>=4 else 3)
	inherited = 0
	match answer:
		HESITATE: early.clear()
		SINGLE: broken = 0
		SWEEP,CHOP: gestures.clear()
		_: replies.clear()

# Practice uses single points. Spend only the turns that cannot
# possibly be needed to finish the eight distinct leads. A split score or
# a neutral result gives him room to make a second choice of range.
func distance(exchange: int, visit: int) -> int:
	real_turn = exchange
	counter = false
	rival.escalate(self)
	var chosen := rival.choose_range(self,exchange)
	if chosen<0: chosen = _choose(exchange,visit)
	if chosen==CLOSE:
		gloves += 1
		last_close = exchange
	elif chosen==FAR:
		throws += 1
		last_throw = exchange
	previous_range = chosen
	return chosen

func _choose(exchange: int, visit: int) -> int:
	var guess := hunch()
	var first := 2 if visit%3==1 else 1
	if gloves==0 and exchange>=first: return CLOSE
	if exchange<4 or previous_range!=SWORD: return SWORD
	var free := GOAL-maxi(you,blob)-maxi(0,8-turns)-int(throws==0)
	# A catch left the score unchanged, so he has room for a reply.
	# Reserve a sword between the rush and a still-mandatory first throw.
	if last_outcome=="guarded" and free>0 and (throws>0 or turns<8) and you>=blob:
		counter = true
		return CLOSE
	# After being poked twice he wants cover. When he's winning he
	# prefers to keep pressing for another couple of attacks.
	if throws==0:
		var due := 5+visit%3
		if recent_hits>=2: due = 4+visit%2
		elif misses>=2: due = 7
		if exchange>=due: return FAR
	if free<=0: return SWORD
	var close_ok := exchange-last_close>=3
	var far_ok := throws>0 and exchange-last_throw>=6 and not last_return
	if relief(): return SWORD
	if far_ok and (last_close_hit or recent_hits>=2): return FAR
	if close_ok and (guess in [SWEEP,CHOP] or last_return or last_outcome=="escape"): return CLOSE
	if close_ok and (exchange-last_close>=5 or exchange==5): return CLOSE
	if far_ok and exchange-last_throw>=9: return FAR
	return SWORD

func remember(outcome: String, gesture: int, wet: bool):
	last_outcome = outcome
	if outcome=="guarded": catches += 1
	last_stroke = gesture
	recent_hits = mini(3,recent_hits+1) if outcome=="hit" else 0
	if previous_range==FAR: last_return = wet
	if previous_range==CLOSE:
		last_close_hit = outcome=="hit"
		last_return = false
	if gesture!=0:
		if gestures.size()==4: gestures.pop_front()
		gestures.append(gesture)

func decide(x: float) -> Dictionary:
	var lead: int
	if turns<leads.size():
		lead = leads[turns]
	else:
		var options := repertoire.duplicate()
		options.erase(previous_tail)
		if hunch()==SINGLE: options.erase(last_pair)
		lead = options.pick_random()
	turns += 1
	var cuts := [lead]
	var easier := relief()
	var ready := turns-last_answer>2 if real_turn==0 else real_turn>=next_trick
	var answer := next_guess() if ready and not easier else 0
	# The centre is a short-term read. Pick the shield side from his
	# committed stance and leave the opposite cheek clear.
	if not easier and pressing() and ready and replies.size()==4 and replies.count(0)>=3 and answer!=SINGLE:
		answer = 1 if lead%2==0 else -1
	# The repeated swipe is countered with the next pair of gloves.
	if answer in [SWEEP,CHOP]: answer = 0
	# Preserve the eight leads, even if an unfamiliar wind-up must go first.
	if answer==HESITATE and (known & (1<<lead))==0: answer = 0
	if answer==SINGLE and lead==last_pair: answer = 0
	if easier:
		if real_turn==0: misses = 0
	elif answer in [HESITATE,SINGLE]:
		spend(answer)
	elif turns>=next_combo and blocks>=2:
		var choices := repertoire.duplicate()
		choices.erase(lead)
		choices.shuffle()
		var back: int = OPPOSITE[lead]
		if back in choices and randf()<0.54:
			choices.erase(back)
			choices.push_front(back)
		cuts.append(choices.pop_front())
		if finished_pairs>=2 and triple_due:
			cuts.append(choices.pop_front())
			triple_due = false
		else:
			triple_due = true
		next_combo = turns+randi_range(1,2)
	if lead not in repertoire: repertoire.append(lead)
	previous_tail = cuts.back()
	var hop := -1
	var goal := x
	if answer!=SINGLE and (turns>=next_step or (turns==3 and cuts.size()>1)):
		hop = randi_range(1,cuts.size()-1) if cuts.size()>1 else 0
		goal = [-0.54,0.54].pick_random() if x==0 else (0.0 if randf()<0.45 else -x)
		next_step = turns+randi_range(1,2)
	var prediction := answer if absi(answer)==1 else 0
	return {"cuts":cuts, "hop":hop, "goal":goal, "guard":prediction, "easy":easier, "answer":answer}

func reveal_guard(side: int):
	covered_side = side
	if lean*side>0: lean -= side*mini(2,absi(lean))
	spend(side)

func observe(side: int):
	if side==0: lean -= signi(lean)
	else: lean = clampi(lean+side*(2 if lean*side<0 else 1),-7,7)
	if replies.size()==4: replies.pop_front()
	replies.append(side)

func intercept(time: float, pair_lead: int, perfect: bool):
	if early.size()==4: early.pop_front()
	early.append(time<0.63)
	if pair_lead>=0:
		last_pair = pair_lead
		broken = broken+1 if perfect else 0

func blocked(pair_finished: bool):
	blocks += 1
	# In mixed play, losing the second blow still loses the exchange.
	if real_turn==0: misses = 0
	if pair_finished: finished_pairs += 1

func resolve(outcome: String, heavy := false):
	if real_turn>0 and outcome!="miss": misses = 0
	if outcome=="miss":
		blob = mini(GOAL,blob+(2 if heavy else 1))
		misses += 1
	elif outcome=="hit":
		you += 1
