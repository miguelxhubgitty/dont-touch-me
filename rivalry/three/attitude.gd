extends RefCounted
## Short performances over existing poses. No timers, hit changes or new turns.
## An expression must yield before the live strike and settle by the next one.
static func beat(t: float, first: float, last: float) -> float:
	return sin(PI*smoothstep(first,last,t))

static func act(d,p) -> float:
	var t: float = d.phase
	var quiet: bool = d.record.data.calm
	var strength := 0.27 if quiet else 1.0
	var finish: bool = d.tactics.you>=8 and d.tactics.you>=d.tactics.blob
	var grin := 0.0
	match d.mode:
		"brace":
			if d.trick!=d.Feint.NONE or d.ranged: return 0.0
			var prep := beat(t,0,d.wind*0.81)
			if d.tactics.rival.fatigue:
				p.lid *= 1-0.72*prep
				p.lean += 0.27*prep*strength
				p.squash += 0.18*prep*strength
			elif d.boasting:
				grin = prep
				p.lid *= 1-0.81*prep
				p.lean -= 0.18*prep*strength
				p.glare *= 1-prep
			elif d.plan.get("guard",0) and d.tactics.close_match() and d.cut==0:
				# His usual match-point stare gives way to a tell on the cheek
				# he has already chosen. The look settles before the live swing.
				p.gaze += d.plan.guard*0.216*prep
				p.lid *= 1-0.54*prep
				p.lean += d.plan.guard*0.09*prep*strength
			elif d.tempo.offered:
				p.gaze += d.record.data.rush_side*0.144*prep
				p.lid *= 1-0.36*prep
				p.lean += 0.126*d.record.data.rush_side*strength*prep
			elif d.tempo.chain>=3 or d.tactics.you==9:
				p.stare = maxf(p.stare,prep)
				p.gaze += sin(t*12)*0.144*prep*strength
				p.squash += prep*0.126*strength
				p.lean -= prep*0.126*strength
			elif d.plan.get("answer",0)!=0:
				# Check the cheek he expects the player to favour.
				p.gaze += 0.108*d.plan.guard*prep if d.plan.guard else 0.081*prep
				p.lid *= 1-0.54*prep
				p.lean += 0.09*prep*strength
			elif finish:
				# Near defeat he bunches up and steels himself.
				p.squash += 0.09*prep*strength
				p.lean += sin(27*t)*0.054*prep*strength
				p.gaze += 0.117*(1-2*smoothstep(0.18,0.36,t))*beat(t,0,0.54)
				p.stare = maxf(p.stare,prep)
			elif d.tactics.blob-d.tactics.you>=2:
				p.squash -= 0.081*prep*strength
				p.lid *= 1-0.36*prep
		"reply":
			if d.ranged: return 0.0
			var peek := beat(t,0,0.9)
			if d.boasting:
				p.lid *= 1-0.945*peek
				grin = peek
			elif d.guard:
				p.gaze += d.guard*0.117*peek
				p.lid *= 1-0.45*peek
				p.glare = maxf(p.glare,peek)
			elif d.perfect or finish:
				# Surprise, a double take, then a resigned stare. No sidestep.
				p.gaze += 0.144*sin(10.8*t)*peek*strength
				p.lid *= 1-0.9*beat(t,0.27,0.45)
				p.stare = 1
				p.glare = 0
				p.squash -= 0.054*peek*strength
		"hit":
			var stunned := beat(t,0.18,0.63)
			p.glare = lerpf(p.glare,0,stunned)
			p.stare = lerpf(p.stare,1,stunned)
			if d.tempo.surprise:
				p.stare = maxf(p.stare,stunned)
				p.glare *= 1-stunned
				p.lean += 0.234*stunned*d.push.x*strength
				p.rise += 0.18*stunned*strength
			elif d.guard and not d.record.data.tricked:
				# Follow the poke to the open cheek, then check the useless shield.
				# Only the eyes turn in quiet mode.
				var look: float = d.guard*(2*smoothstep(0.369,0.468,t)-1)
				var take := beat(t,0.207,0.702)
				p.gaze = lerpf(p.gaze,0.207*look,take)
				p.lid *= 1-0.81*beat(t,0.36,0.477)
				p.lean += 0.18*look*take*strength
				p.squash += 0.117*beat(t,0.45,0.702)*strength
			elif d.baited or d.boasting:
				p.lid *= 1-0.63*stunned
				p.gaze -= 0.171*stunned
				p.squash += 0.153*strength*stunned
			elif d.tactics.recent_hits>=2:
				# Shiver with frustration and glare back just before the reset.
				var bristle := beat(t,0.27,0.72)
				p.glare = maxf(p.glare,bristle)
				p.lid *= 1-0.45*bristle
				p.lean += 0.117*sin(36*t)*bristle*strength
				p.squash += 0.108*bristle*strength
		"guarded","miss","escape":
			var smug: bool = d.mode=="guarded"
			var rise := 0.09 if smug or d.ranged else 0.27
			grin = smoothstep(rise,rise+0.117,t)*(1.0-smoothstep(0.54,0.72,t))
			if d.mode=="escape": grin *= 0.54
			p.glare *= 1.0-grin
			p.stare *= 1.0-grin
			if smug and d.guard:
				# Peek over the successful guard before looking back at the player.
				p.gaze += d.guard*0.18*beat(t,0.09,0.54)
				p.lean += d.guard*0.216*grin*strength
			else:
				p.lean += (0.216 if smug else -0.126)*grin*strength
			p.squash -= 0.099*grin*strength
			p.rise += 0.09*grin*strength*absf(sin(18*t))
		"result":
			if d.tactics.surrendered or d.tactics.blob>=10:
				grin = smoothstep(0,0.27,t)*(1-smoothstep(1.08,1.62,t))
				if d.tactics.surrendered:
					p.lean += 0.189*sin(t*13.5)*strength*grin
					p.rise += 0.18*absf(sin(t*13.5))*strength*grin
					p.lid *= 1-0.54*grin
				p.glare *= 1.0-grin
			else:
				var sulk := beat(t,0.27,1.98)
				p.lid *= 1-0.63*sulk
				p.lean -= 0.162*sulk*strength
				p.gaze -= 0.135*sulk
	p.lid = clampf(p.lid,0.063,1)
	p.gaze = clampf(p.gaze,-0.207,0.207)
	return grin

static func sweat(d):
	if d.record.data.calm: return
	var panic: bool = (d.mode=="reply" and not d.guard and (d.perfect or d.tactics.you>=8)) or (d.mode=="brace" and d.tempo.chain>=3)
	if d.ranged or not panic: return
	var t := clampf(d.phase/0.63,0,1)
	var actor: Node3D = d.rig.actor
	var start: Vector2 = d.camera.unproject_position(actor.to_global(Vector3(0.72,1.53,0)))
	for i in 2:
		var u := clampf(t*1.35-0.27*i,0,1)
		var at: Vector2 = start+Vector2(9+u*(24+9*i),-18*sin(PI*u)+27*u*i)*d.unit
		d.shot.drop(d.hud,at,4.5*d.unit*sin(PI*u),0.90,PI/-2+1.35*u)
