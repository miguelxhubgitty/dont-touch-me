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
var last_guard := -3
var leads := []
var previous_tail := -1
var next_combo := 3
var next_step := 2
var triple_due := true

func _init(previous_opening := -1):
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

func decide(x: float) -> Dictionary:
	var lead: int
	if turns<leads.size():
		lead = leads[turns]
	else:
		var options := repertoire.duplicate()
		options.erase(previous_tail)
		lead = options.pick_random()
	turns += 1
	var cuts := [lead]
	var easier := misses>=2
	if easier:
		misses = 0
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
	if turns>=next_step or (turns==3 and cuts.size()>1):
		hop = randi_range(1,cuts.size()-1) if cuts.size()>1 else 0
		goal = [-0.54,0.54].pick_random() if x==0 else (0.0 if randf()<0.45 else -x)
		next_step = turns+randi_range(1,2)
	var prediction := 0
	if turns-last_guard>2 and replies.size()==4:
		for side in [-1,1]:
			if replies.count(side)>=3: prediction = side
	return {"cuts":cuts, "hop":hop, "goal":goal, "guard":prediction, "easy":easier}

func reveal_guard():
	last_guard = turns
	replies.clear()

func observe(side: int):
	if replies.size()==4: replies.pop_front()
	replies.append(side)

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
