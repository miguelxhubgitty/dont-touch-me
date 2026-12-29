extends RefCounted
## Only durable outcomes go into the lab record. A new fight always starts 0–0.
const TOY := "Wind-up toy"
const LONGER := "Longer lure"
const REBOUND := "Rebound"
const DECOY := "Decoy hand"
const WIDE := "Long parry"
const MASTER := "Perfect timing"
const RESCUE := "Emergency guard"
const REFLECT := "Reflection"
const SLAP := "Counter slap"
const DOUBLE := "Double poke"
const BREAK := "Shield breaker"
const RIPOSTE := "Riposte"
const PATHS := [[TOY,LONGER,REBOUND,DECOY],[WIDE,MASTER,RESCUE,REFLECT],[SLAP,DOUBLE,BREAK,RIPOSTE]]
const MAX_SKILLS := 12

func available(item: String) -> bool:
	if item in data.skills: return false
	for path in PATHS:
		var i: int = path.find(item)
		if i<0: continue
		if item==REBOUND: return TOY in data.skills
		if item==DECOY: return LONGER in data.skills and REBOUND in data.skills
		return i==0 or path[i-1] in data.skills
	return false
# Additive defaults allow a 5.6 player to keep both generations and all purchases.
const OPTIONAL := ["proficiency","assist","eager","bypass","lures","rhythm","lean","rush_side","best_chain","best_margin","news","feats","souvenir","calm","run","last","ducks","dares","daily","haptics","style","days","returns"]
var data := {
	"proficiency":0, "assist":false, "eager":0, "bypass":0, "lures":0, "rhythm":0,
	"returns":0, "lean":0, "rush_side":0, "best_chain":0, "best_margin":0,
	"run":0, "last":"", "ducks":0, "dares":0, "daily":{}, "days":0, "haptics":false, "style":true,
	"feats":0, "news":false, "souvenir":-1, "calm":false,
	"touches":0, "blocks":0, "victories":0, "losses":0, "streak":0, "best":0,
	"skills":[], "tricked":false, "muted":false, "slow":false,
	"known":0, "bet":0, "opening":-1, "pair":-1
}
var prefix := ""
var generation := 0
var warning := ""

func points() -> int:
	return maxi(0, floori(data.touches/10.0)-data.skills.size())

func unlock(item := TOY) -> bool:
	if not available(item) or points()==0: return false
	if not warning.is_empty(): return false
	var pending: bool = data.news
	data.skills.append(item)
	data.news = false
	save()
	if not warning.is_empty():
		data.news = pending
		data.skills.erase(item)
		return false
	return true

func tea() -> bool:
	return (data.victories+data.losses)%2==1

func record(hit: bool, finished: bool):
	if hit:
		data.touches += 1
		if data.touches%10==0 and data.skills.size()<MAX_SKILLS: data.news = true
	if not finished: return
	if hit:
		data.victories += 1
		data.run = 0
		data.last = "lost"
		data.streak += 1
		data.best = maxi(data.best,data.streak)
	else:
		data.losses += 1
		data.run += 1
		data.last = "won"
		data.streak = 0

func _latest(base: String, legacy := false) -> Dictionary:
	var best := {}
	for slot in 2:
		var f := FileAccess.open(base+str(slot)+".json",FileAccess.READ)
		if not f: continue
		var json := JSON.new()
		if json.parse(f.get_as_text())!=OK: continue
		var item = json.data
		if not item is Dictionary or not item.get("memory") is Dictionary: continue
		var gen = item.get("generation")
		if typeof(gen) not in [TYPE_INT,TYPE_FLOAT] or gen<=best.get("generation",0): continue
		var m: Dictionary = item.memory
		if not legacy:
			var valid := true
			for key in data:
				if key in OPTIONAL and not m.has(key): continue
				if data[key] is int:
					if typeof(m.get(key)) not in [TYPE_INT,TYPE_FLOAT]: valid = false
				elif typeof(m.get(key))!=typeof(data[key]): valid = false
			# JSON numbers are floats. Membership of an integer array is strict.
			if not valid or int(m.bet) not in [-1,0,1,2,3,4,5]: continue
		best = item
	return best

func restore(base: String, old := ""):
	prefix = base
	var item := _latest(base)
	if item.is_empty():
		if FileAccess.file_exists(prefix+"0.json") or FileAccess.file_exists(prefix+"1.json"):
			warning = "Save unreadable · practice only"
			return
		if old.is_empty(): return
		# Import the old projected duel once. Never write either legacy slot.
		item = _latest(old,true)
		if item.is_empty(): return
	else:
		generation = int(item.generation)
	var m: Dictionary = item.memory
	if generation==0 and not m.has("duel") and not m.has("touches"):
		var stage := int(m.get("stage",0))
		m.touches = int(m.get("laps",0))*9+stage+int(m.get("pokes",0))+(4 if stage>0 else 0)
	for key in data:
		if not m.has(key): continue
		if data[key] is int: data[key] = int(m[key])
		elif typeof(m[key])==typeof(data[key]): data[key] = m[key]
	if not m.has("feats"):
		if data.blocks>0: data.feats |= 1
		if data.touches>0: data.feats |= 2
		if data.victories>0: data.feats |= 128
	if generation==0: save()

func save():
	if prefix.is_empty() or not warning.is_empty(): return
	# Keep the previous complete generation until this write is readable.
	if int(_latest(prefix).get("generation",0))!=generation:
		warning = "Save changed · reopen the duel"
		return
	var next := generation+1
	var f := FileAccess.open(prefix+str(next%2)+".json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"generation":next,"memory":data}))
		f.flush()
		if f.get_error()==OK:
			generation = next
			return
	warning = "Unable to save · practice only"
