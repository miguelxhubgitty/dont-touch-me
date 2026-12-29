extends RefCounted
## A counter opens an attack during his next combination. Never skip a sword lead.
var chain := 0
var ready := false
var offered := false
var armed := false
var surprise := false
var predicted := false
var best := 0
var old_best := 0
var old_margin := 0
var prior_rank := 0

func begin(m):
	chain = 0
	best = 0
	ready = false
	offered = false
	armed = false
	surprise = false
	predicted = false
	old_best = m.best_chain
	old_margin = m.best_margin
	prior_rank = rank_id(m)

func block():
	chain += 1
	if chain%3==0: ready = true

func finish(d,outcome):
	var m: Dictionary = d.record.data
	if outcome=="miss":
		chain = 0
		ready = false
	if outcome=="hit" and not surprise and d.mode=="reply" and d.guard:
		# A clean side switch makes him doubt an earlier guess.
		if d.baited: m.rush_side = 0
	best = maxi(best,chain)
	m.best_chain = maxi(m.best_chain,best)
	if d.tactics.you==10: m.best_margin = maxi(m.best_margin,10-d.tactics.blob)

func windup(d):
	armed = false
	offered = ready and d.mixed and not d.practice_feints and not d.ranged and d.trick==d.Feint.NONE and (d.cut>0 or d.boxing)
	if offered:
		# In a rapid chain the redirect itself is the player's rush window.
		# Keep all 360 ms without adding a full second preparation.
		d.wind = 0.36 if d.plan.has("chain") else d.wind+0.36

func live(d) -> bool:
	if not offered or d.mode!="brace": return false
	var margin := 0.0 if d.plan.has("chain") else 0.09
	return d.phase>=margin and d.phase<d.wind-margin

func strike(d,p: Vector2) -> bool:
	if not armed or not live(d) or not d.on_body(p): return false
	var axis: Vector2 = p-d.wind_origin
	if absf(axis.x)<45*d.unit or absf(axis.x)<absf(axis.y): return false
	var side := -signi(int(axis.x))
	armed = false
	ready = false
	offered = false
	d.trace.clear()
	predicted = d.record.data.rush_side==side and not d.tactics.relief()
	d.record.data.rush_side = side if not predicted else 0
	d.last_poke = (p-d.screen/2)/d.unit
	d.push = axis.normalized()
	if predicted:
		d.guard = side
		d.resolve("guarded")
	else:
		surprise = true
		d.resolve("hit")
	d.pose()
	return true

func guide(d):
	var target: Vector2 = d.camera.unproject_position(d.rig.actor.to_global(Vector3(0,0.9,0.72)))
	for side in [-1,1]:
		var step := 0.0 if d.record.data.calm else 12.0*sin(9*d.phase)
		var tip: Vector2 = target+Vector2(side*(72-step),0)*d.unit
		var ink: Color = d.RUST if d.record.data.rush_side==side else d.TEAL
		if side==d.record.data.rush_side:
			for y in [-1,1]:
				var bar: Vector2 = Vector2(9,y*9)*d.unit
				d.hud.draw_line(tip-bar,tip+bar,ink,4*d.unit,true)
			continue
		for y in [-1,1]:
			d.hud.draw_line(tip,tip+Vector2(side*12,y*12)*d.unit,ink,4*d.unit,true)

const TITLES := ["Newcomer","Pest","Challenger","Rival","Nemesis","Legend"]
const MILESTONES := [0,1,3,6,12,24]
func rank_id(m) -> int:
	var id := 0
	while id+1<MILESTONES.size() and m.victories>=MILESTONES[id+1]: id += 1
	return id

func rank_text(m) -> String:
	var id := rank_id(m)
	if id==TITLES.size()-1: return "Legend  ·  %d wins"%m.victories
	var left: int = MILESTONES[id+1]-m.victories
	return "%s  ·  %d %s to %s"%[TITLES[id],left,"win" if left==1 else "wins",TITLES[id+1]]
