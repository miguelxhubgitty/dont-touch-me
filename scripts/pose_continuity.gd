extends RefCounted
## Final local channels only. Never interpolate world position, collision targets or flight.
## Both renderers can hand the next action the current visible pose, even mid-handoff.
class Pose:
	var shape: Vector2
	var roll: float
	var look: Vector2
	var aperture: float
	var hum: float
	var yawn: float
	var contact: float
	var offset: float

	func _init(actor, authored: bool) -> void:
		shape = actor.breathing.scale if authored else actor._fallback_body_scale()
		roll = actor.breathing.rotation if authored else actor.body_angle
		look = actor.eyes.position + Vector2(0, 113) if authored else actor.gaze
		aperture = actor.eyes.scale.y if authored else actor.eye_open
		hum = actor.humming_squint
		yawn = actor._yawn_opening_ratio(actor.yawn_mouth)
		contact = actor.contact_squint
		offset = actor.body_position.y - actor.anchor.y + actor.reaction_elevation

	func apply(actor, authored: bool, source: Pose, t: float) -> void:
		shape = source.shape.lerp(shape, t)
		roll = lerpf(source.roll, roll, t)
		look = source.look.lerp(look, t)
		aperture = lerpf(source.aperture, aperture, t)
		offset = lerpf(source.offset, offset, t)
		if actor.reaction == actor.Reaction.NONE:
			hum = lerpf(source.hum, hum, t)
			# A walk can cut a yawn short. Let the mouth finish closing on the first step.
			if actor.yawn_mouth.is_empty() and source.yawn > 0.0 and actor.spatial.walking:
				yawn = source.yawn * (1.0 - t)
				actor._set_yawn_mouth(yawn)
		# Consent withdrawal and poke interrupts must lose the happy squint immediately.
		if actor.reaction == actor.Reaction.NONE and (actor.relationship == null \
				or (actor.relationship.refusal_time <= 0 and actor.relationship.phase != actor.relationship.Phase.SPACE)):
			contact = lerpf(source.contact, contact, t)
		actor.display_pose = self
		actor.visual.position.y = actor.anchor.y - actor.reaction_elevation + offset
		if authored:
			actor.breathing.scale = shape
			actor.breathing.rotation = roll
			actor.eyes.position = look - Vector2(0, 113)
			actor.eyes.scale.y = aperture
			actor.eyes.visible = aperture > 0.001

var previous: Pose
var source: Pose
var start := 0.0
var duration := 0.0
var last_clock := -1.0
var size := Vector2.ZERO
var action := 0
var idle := 0
var phase := 0
var contact_phase := 0
var direction := Vector2.ZERO
var last_gaze := Vector2.ZERO
var watching := false
var asleep := false

func sample(actor) -> void:
	var room = actor.spatial
	if room == null:
		return # Standalone authoring previews sample the raw tracks.
	var routine = room.activities
	var walking: bool = room.walking
	var travel: Vector2 = room.walk_direction if walking else Vector2.ZERO
	var activity: int = routine.phase
	var yarn: bool = activity == routine.Phase.KNIT and routine.routine().watching()
	var relation: int = actor.relationship.phase if actor.relationship != null else 0
	var authored: bool = actor.uses_authored_visual()
	var pose := Pose.new(actor, authored)
	var dt: float = actor.clock - last_clock
	var reset: bool = previous == null or dt < 0.0 or dt > 0.135 or size != actor.last_size \
		or (dt == 0.0 and action != actor.reaction and actor.reaction == actor.Reaction.NONE) \
		or actor._startled_active() or room.activity.startled
	if reset:
		source = null
	else:
		var handoff := 0.0
		if action != actor.reaction:
			# Preserve the attack of the incoming recoil and the immediate startled wake.
			handoff = 0.09 if actor.reaction != actor.Reaction.NONE else 0.135
		elif actor.reaction == actor.Reaction.NONE:
			if direction.is_zero_approx() != travel.is_zero_approx() or (walking and direction.dot(travel) < 0.72):
				handoff = 0.135
			elif phase != activity or watching != yarn or contact_phase != relation or idle != actor.active_idle:
				handoff = 0.18
			elif asleep and not actor.asleep:
				handoff = 0.27
			elif not walking and activity == 0 and relation == 0 and idle == 0 and actor.idle_gaze != last_gaze:
				handoff = 0.09
		if handoff > 0.0:
			source = previous
			start = last_clock
			duration = handoff
		if source != null:
			if actor.clock >= start + duration:
				source = null
			else:
				pose.apply(actor, authored, source, smoothstep(0.0, duration, actor.clock - start))
	previous = pose
	last_clock = actor.clock
	size = actor.last_size
	action = actor.reaction
	idle = actor.active_idle
	phase = activity
	watching = yarn
	last_gaze = actor.idle_gaze
	direction = travel
	contact_phase = relation
	asleep = actor.asleep
