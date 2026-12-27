extends RefCounted
## Only the first cut is guaranteed to survive misses and perfect blocks.
const GOAL := 10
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
var known := 0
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

func over() -> bool:
	return you>=GOAL or blob>=GOAL

func hunch() -> int:
	if inherited and not over(): return inherited
	if broken>=2: return SINGLE
	if replies.size()==4:
		for side in [-1,1]:
			if replies.count(side)>=3: return side
	if early.size()==4 and early.count(true)>=3: return HESITATE
	return 0

func spend(answer: int):
	last_answer = turns
	inherited = 0
	match answer:
		HESITATE: early.clear()
		SINGLE: broken = 0
		_: replies.clear()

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
	var easier := misses>=2
	var answer := hunch() if turns-last_answer>2 and not easier else 0
	# Preserve the eight leads, even if an unfamiliar wind-up must go first.
	if answer==HESITATE and (known & (1<<lead))==0: answer = 0
	if answer==SINGLE and lead==last_pair: answer = 0
	if easier:
		misses = 0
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
	spend(side)

func observe(side: int):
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
	misses = 0
	if pair_finished: finished_pairs += 1

func resolve(outcome: String):
	if outcome=="miss":
		blob += 1
		misses += 1
	elif outcome=="hit":
		you += 1
