extends RefCounted
## Mastery is permanent. Activations last one match, including across pauses.
const M := preload("memory.gd")
const LABELS := ["Distraction","Defence","Counter"]
const HELP := {
	M.TOY:"Distract him during an attack",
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
	M.WIDE:"The sword slows just before impact.",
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

# There are only three possible first purchases. Show their purpose together
# before the full tree matters. The buttons use the normal purchase path.
func first_choice(d,s,t: float):
	var points: int = d.record.points()
	d.label(s.at(d,0,-150),"Choose your first trick",s.INK,25)
	var detail := "10 hits earned you a skill point" if points==1 else "%d points saved · Each trick costs 1"%points
	d.label(s.at(d,0,-119),detail,s.GREEN,16)
	var cards := StyleBoxFlat.new()
	cards.bg_color = Color("f4e8d5")
	cards.set_corner_radius_all(roundi(18*d.unit))
	for i in M.PATHS.size():
		var y := -68+74*i
		var item: String = M.PATHS[i][0]
		var bump := 0.0 if d.record.data.calm else sin(PI*smoothstep(0.54+0.09*i,0.9+0.09*i,t))
		d.hud.draw_style_box(cards,Rect2(s.at(d,-207,y-33),Vector2(414,66)*d.unit))
		var pos: Vector2 = s.at(d,-163,y-6*bump)
		if item==M.TOY:
			d.pastime.duck(d.hud,pos,0.81*d.unit,t)
		elif item==M.WIDE:
			d.hud.draw_set_transform(pos+Vector2.RIGHT*9*d.unit,-0.45-0.27*bump,Vector2.ONE*0.207*d.unit)
			d.Player.blade(d.hud,false)
		else:
			d.hud.draw_set_transform(pos-Vector2.DOWN*9*d.unit,0.18+0.27*bump,Vector2.ONE*0.45*d.unit)
			d.Player.glove(d.hud)
		d.hud.draw_set_transform(Vector2.ZERO)
		var purpose: String = ["Distract him, then poke","More time to parry twice","Swipe in after a punch"][i]
		d.label(s.at(d,-9,y-11),"Wind-up Duck" if item==M.TOY else item,s.INK,19)
		d.label(s.at(d,-9,y+12),purpose,s.GREEN,15)
		s.button(d,item,"Learn",153,y,90,true,51)
	s.button(d,s.back,"Save for later",0,145,207)

func draw(d,s,t: float):
	var m: Dictionary = d.record.data
	var points: int = d.record.points()
	var reveal: bool = s.page=="reward"
	var name := "+1 skill point!" if reveal else "Tricks"
	if s.page=="demo":
		s.demo_card(d,t)
		return
	if reveal and t<0.54 and not m.calm:
		d.label(s.at(d,0,-126),name,s.INK,27)
		s.key_burst(d,s.at(d,0,0),t)
		d.label(s.at(d,0,126),"10 hits landed",s.GREEN,18)
		return
	if reveal and m.skills.is_empty() and points>0:
		first_choice(d,s,t)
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
		d.label(at,str(i+1),s.PAPER if owned else s.INK,13)
		d.label(s.at(d,-45,y-9),title,s.INK,16)
		d.label(s.at(d,-45,y+9),info,s.GREEN if owned else s.INK,13)
		if owned: s.button(d,"about"+str(i),"Learned",144,y,108)
		elif open and points: s.button(d,item,"Get · 1 pt",144,y,108,true)
		else: d.label(s.at(d,144,y),"1 point" if open else "Locked",s.INK,15)
	s.button(d,s.back,"Later" if reveal else "Back",0,148,180)
