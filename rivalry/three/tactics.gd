extends RefCounted
## Per-match decisions. Choose the entire string before the first wind-up.
## Direction indices follow sword.gd CUTS. Each constituent is shown alone first.
const INTRO := [0,1,2,3,4,6,5,7]
const PAIRS := [[0,1],[1,0],[4,6],[5,7],[3,2]]
const TRIPLES := [[0,1,2],[1,0,2]]
const GOAL := 10

var you := 0
var blob := 0
var blocks := 0
var finished_pairs := 0
var misses := 0
var singles := 0
var strings := 0
var turns := 0
var repertoire: Array = []
var replies: Array[int] = []
var last_guard := -3
var since_string := 0
var since_step := 2
var previous_cut := -1
var last_string: Array = []
var seen_strings: Array = []

func over() -> bool:
	return you>=GOAL or blob>=GOAL

func decide(x: float) -> Dictionary:
	turns += 1
	var cuts: Array = []
	var hop := -1
	var goal := x
	var easier := misses>=2
	var learn := singles<INTRO.size()
	var ready := blocks>=2 and since_string>=(2 if learn else 1)
	if easier:
		misses = 0
		cuts = [0 if previous_cut!=0 else 1]
	elif ready:
		var options := []
		for pair in PAIRS:
			if pair[0] in repertoire and pair[1] in repertoire:
				options.append(pair)
		if finished_pairs>=2 and 2 in repertoire and strings%3==2:
			options = TRIPLES
		# Repeat the first return with one change in footwork before
		# adding different patterns. Later choices vary between matches.
		if strings==1:
			cuts = PAIRS[0]
		elif strings==0:
			cuts = options[0]
		else:
			var choices := options.duplicate()
			if choices.size()>1: choices.erase(last_string)
			cuts = choices.pick_random()
		if cuts in seen_strings and since_step>=2:
			hop = cuts.size()-1
			goal = 0.54*(1 if x<0 else -1)
			if x==0: goal = [-0.54,0.54].pick_random()
			since_step = 0
		else:
			since_step += 1
		if cuts not in seen_strings: seen_strings.append(cuts)
		last_string = cuts
		strings += 1
		since_string = 0
	else:
		if learn:
			cuts = [INTRO[singles]]
			repertoire.append(cuts[0])
		else:
			var choices := repertoire.duplicate()
			choices.erase(previous_cut)
			cuts = [choices.pick_random()]
		singles += 1
		since_string += 1
	previous_cut = cuts.back()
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
