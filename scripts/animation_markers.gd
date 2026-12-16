extends RefCounted
## Passive, edge-triggered visual cues. Sample on the game clock, never in _draw.
## Existing reaction, jump, idle and sleep-enter sounds retain their original owners.
var clock := -1.0
var bed := 0
var phase := 0
var elapsed := 0.0
var stride := -1.0
var asleep := false
var contact := 0
var refusal := 0.0
var retreat := false

func sample(actor) -> void:
	var room = actor.spatial
	if room == null or actor.clock <= clock:
		return
	clock = actor.clock
	var rest = room.activity
	if rest.phase != bed:
		if bed == rest.Phase.ENTRY and rest.phase == rest.Phase.SLEEP:
			actor.animation_marker.emit(&"bed.land")
		elif rest.phase == rest.Phase.EXIT:
			actor.animation_marker.emit(&"bed.exit")
		bed = rest.phase
	if asleep and not actor.asleep and actor.reaction == actor.Reaction.NONE and not rest.startled:
		actor.animation_marker.emit(&"wake.stir")
	asleep = actor.asleep
	if room.walking and stride > room.walk_fraction:
		actor.animation_marker.emit(&"zoom.step" if room.activities.phase == room.activities.Phase.DASH else &"walk.step")
	stride = room.walk_fraction if room.walking else -1.0
	if actor.relationship != null:
		_expression(actor, actor.relationship)
	_activity(actor, room.activities)

func _expression(actor, r) -> void:
	if r.phase != contact:
		if contact == r.Phase.PET:
			actor.animation_marker.emit(&"pet.end")
		if r.phase == r.Phase.PET:
			actor.animation_marker.emit(&"pet.begin")
		if r.phase == r.Phase.MORE:
			actor.animation_marker.emit(&"pet.more")
		contact = r.phase
	if r.refusal_time > refusal:
		actor.animation_marker.emit(&"pet.refuse")
	refusal = r.refusal_time
	if r.is_retreating() and not retreat:
		actor.animation_marker.emit(&"retreat.start")
	retreat = r.is_retreating()

func _activity(actor, a) -> void:
	var p = a.Phase
	if a.phase != phase:
		phase = a.phase
		elapsed = 0.0
		match phase:
			p.REACH, p.RETURN:
				var lift: bool = phase == p.REACH
				match a.kind:
					a.Kind.READ: actor.animation_marker.emit(&"read.lift" if lift else &"read.close")
					a.Kind.TEA: actor.animation_marker.emit(&"tea.cup")
					a.Kind.KNIT: actor.animation_marker.emit(&"knit.lift" if lift else &"knit.done")
			p.WIND_UP: actor.animation_marker.emit(&"zoom.wind_up")
			p.DASH: actor.animation_marker.emit(&"zoom.launch")
			p.LAND: actor.animation_marker.emit(&"zoom.land")
			p.CHEW: actor.animation_marker.emit(&"snack.chew")
	var now: float = a.elapsed
	match phase:
		p.READ:
			for at in a.Read.PAGE_TURNS:
				if elapsed < at and now >= at:
					actor.animation_marker.emit(&"read.page")
		p.BLOW:
			for at in a.Tea.PUFFS:
				if elapsed < at and now >= at:
					actor.animation_marker.emit(&"tea.blow")
		p.SIP:
			for beat in [0.5, 1.5]:
				var at: float = beat * a.Tea.ONE_SIP
				if elapsed < at and now >= at:
					actor.animation_marker.emit(&"tea.sip")
		p.BITE:
			var bite: float = a.Snack.BITE_TIME * 0.5
			if elapsed < bite and now >= bite:
				actor.animation_marker.emit(&"snack.bite")
		p.KNIT:
			var stitch: float = a.Knit.STITCH
			if elapsed < a.Knit.ROLL_AT and now >= a.Knit.ROLL_AT and a.routine().watching():
				actor.animation_marker.emit(&"knit.roll")
			if not a.routine().watching() and floori(elapsed / stitch + 0.5) < floori(now / stitch + 0.5):
				actor.animation_marker.emit(&"knit.stitch")
	elapsed = now
