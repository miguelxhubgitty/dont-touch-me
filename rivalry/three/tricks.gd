extends RefCounted
## Mastery is permanent. Activations last one match, including across pauses.
const M := preload("res://three/memory.gd")
const LABELS := ["Distraction","Defence","Counter"]
const HELP := {
	M.TOY:"Interrupt a punch, combo or guard",
	M.LONGER:"Keep his attention 0.9 s longer",
	M.REBOUND:"The duck bounces back for a poke",
	M.DECOY:"Fake the first duck he would kick",
	M.WIDE:"Slow two late sword swings",
	M.MASTER:"Perfect starts earlier twice",
	M.RESCUE:"Stop a miss at 7+ against you",
	M.REFLECT:"Turn one glancing bat into a return",
	M.SLAP:"Swipe in after a punch to score",
	M.DOUBLE:"Retry one poke caught by a guard",
	M.BREAK:"Swipe into the shield to break it",
	M.RIPOSTE:"Tap during a perfect sword block"
}
const TIP := {
	M.DECOY:"Even a wary rival follows the fake hand.",
	M.WIDE:"Watch the steel slow just before impact.",
	M.MASTER:"Gold strikes now start 0.09 seconds sooner.",
	M.RESCUE:"One late miss becomes a neutral turn.",
	M.REFLECT:"You still have to touch the balloon.",
	M.SLAP:"Swipe onto him from outside his body.",
	M.DOUBLE:"Tap again before the second chance ends.",
	M.BREAK:"Start outside him. Sweep across the rim.",
	M.RIPOSTE:"Tap him on the gold flash to strike early."
}
var path := 0
var used := {}
var callout := ""
var until := 0.0
var slowing := false

func reset():
	used.clear()
	slowing = false
	until = 0.0

func ready(d,item: String) -> bool:
	var limit := 2 if item in [M.WIDE,M.MASTER] else 1
	return d.mixed and not d.practice_feints and item in d.record.data.skills and used.get(item,0)<limit

func use(d,item: String) -> bool:
	if not ready(d,item): return false
	used[item] = used.get(item,0)+1
	callout = item
	until = d.clock+0.63
	return true

func draw(d,s,t: float):
	var m: Dictionary = d.record.data
	var points: int = d.record.points()
	var reveal: bool = s.page=="reward"
	var name := "+1 skill point!" if reveal else "Tricks"
	if s.page=="demo":
		s.demo_card(d,t)
		return
	if reveal and t<0.54:
		d.label(s.at(d,0,-117),name,s.INK,27)
		s.key_burst(d,s.at(d,0,0),t)
		return
	d.label(s.at(d,-81,-153),name,s.INK,22)
	d.label(s.at(d,102,-153),"%d available"%points,s.GREEN,16)
	for i in 3:
		s.button(d,"path"+str(i),LABELS[i],(i-1)*135,-105,129,i==path)
	for i in 4:
		var item: String = M.PATHS[path][i]
		var owned: bool = item in m.skills
		var open: bool = d.record.available(item)
		var y := -54+50*i
		var title: String = "Wind-up Duck" if item==M.TOY else item
		var info: String = HELP[item]
		var at: Vector2 = s.at(d,-184,y)
		if i<3:
			d.hud.draw_line(at,at+Vector2.DOWN*50*d.unit,s.GOLD if owned else Color("e1cdb6"),3*d.unit,true)
		d.hud.draw_circle(at,11*d.unit,s.GREEN if owned else s.GOLD if open else Color("dacbb9"),true,-1,true)
		d.label(at,"✓" if owned else str(i+1),s.PAPER if owned else s.INK,13)
		d.label(s.at(d,-45,y-9),title,s.INK,16)
		d.label(s.at(d,-45,y+9),info,s.GREEN if owned else s.INK,13)
		if owned: s.button(d,"about"+str(i),"Learned",144,y,108)
		elif open and points: s.button(d,item,"Get · 1 pt",144,y,108,true)
		else: d.label(s.at(d,144,y),"1 point" if open else "Locked",s.INK,15)
	s.button(d,s.back,"Later" if reveal else "Back",0,148,180)
