extends "res://scripts/blob.gd"
## Native scene and procedural fallback share the same final pose and event clock.
signal animation_marker(cue: StringName)

var continuity := Continuity.new()
var markers := preload("res://scripts/animation_markers.gd").new()

const VisualScene = preload("res://scenes/blob/blob.tscn")
const AUTHORED_REACTIONS := {Reaction.BLINK:"reaction_blink",Reaction.SIDE_EYE:"reaction_side_eye",Reaction.SQUISH:"reaction_squish",Reaction.IRRITATED:"reaction_irritated",Reaction.DONT:"reaction_dont",Reaction.SERIOUSLY:"reaction_seriously",Reaction.SLIDE:"reaction_slide",Reaction.JUMP:"reaction_jump",Reaction.SHAKE:"reaction_shake",Reaction.FLATTEN:"reaction_flatten",Reaction.TURN:"reaction_turn",Reaction.STOP:"reaction_stop",Reaction.SIGN:"reaction_sign",Reaction.BOX:"reaction_box",Reaction.RUN:"reaction_run",Reaction.WAKE:"reaction_wake",Reaction.RECOIL:"reaction_recoil",Reaction.PUFFER_HUFF:"reaction_puffer_huff"}
const MODEL_EYE_REACTIONS := [Reaction.FLATTEN, Reaction.TURN, Reaction.STOP, Reaction.SIGN, Reaction.BOX, Reaction.RUN, Reaction.WAKE, Reaction.RECOIL, Reaction.PUFFER_HUFF]
const BubbleDrawer = preload("res://scripts/bubble_foreground.gd")
const FlatPolygon2D = preload("res://scripts/flat_polygon_2d.gd")

class Props extends Node2D:
	var actor

	func _draw() -> void:
		if actor.sign_amount > 0:
			actor._draw_sign(self)
		if actor.box_amount > 0:
			actor._draw_box(self)

class TurnDetails extends Node2D:
	var actor

	func _draw() -> void:
		var amount: float = actor.turn_amount
		if amount > .1:
			draw_arc(Vector2(0,-105),21,.35,1.5,20,Color(.30,.30,.31,amount*.45),2,true)
		var flash: float = actor.touch_flash
		if flash > 0:
			for side in [-1.0,1.0]:
				draw_line(Vector2(side*136,-143),Vector2(side*(136+13*flash),-151),Color(actor.MUTED,flash),3,true)
var use_adobe_idle := true
var use_adobe_reactions := true
var visual: Node2D
var player: AnimationPlayer
var eyes: Node2D
var idle_outline := PackedVector2Array()
var outline_bounds := Rect2()
var breathing: Node2D
var visual_reaction := Reaction.NONE
var reaction_templates: Dictionary = {}
var pending_entry: Dictionary = {}
var bubble_drawer: Node2D
var left_eye: FlatPolygon2D
var right_eye: FlatPolygon2D
var mouth: FlatPolygon2D
var mouth_mid: FlatPolygon2D
var mouth_tongue: FlatPolygon2D
var mouth_highlight: FlatPolygon2D
var oval_eye := PackedVector2Array()
var eyes_morphed := false
var turn_details: TurnDetails
var props: Props

func _ready() -> void:
	visual = VisualScene.instantiate()
	idle_outline = visual.get_meta("resting_body_outline",PackedVector2Array())
	if not idle_outline.is_empty():
		outline_bounds = Rect2(idle_outline[0],Vector2.ZERO)
		for point in idle_outline: outline_bounds = outline_bounds.expand(point)
	add_child(visual)
	# Polygon2D redraws hit a Godot 4.7.2 WebGL bug (see flat_polygon_2d.gd). Swap the eyes
	# before the AnimationPlayer starts so its Left/Right track paths resolve to the new nodes.
	for eye_name in ["Left", "Right"]:
		FlatPolygon2D.replace(visual.get_node("Breathing/Eyes/" + eye_name))
	breathing = visual.get_node("Breathing")
	player = visual.get_node("BreathingPlayer")
	# Native resources are editable/shared on disk, but entry/exit keys are local.
	var library := player.get_animation_library("").duplicate(true) as AnimationLibrary
	player.remove_animation_library("")
	player.add_animation_library("",library)
	for name in AUTHORED_REACTIONS.values():
		var animation := player.get_animation(name)
		var tracks: Array = []
		for track in range(animation.get_track_count()):
			var values: Array = []
			for key in range(animation.track_get_key_count(track)):
				values.append(animation.bezier_track_get_key_value(track,key))
			tracks.append(values)
		reaction_templates[name] = tracks
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play("breathe")
	var blink: AnimationPlayer = visual.get_node("BlinkPlayer")
	blink.stop()
	blink.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	eyes = visual.get_node("Breathing/Eyes")
	left_eye = eyes.get_node("Left")
	right_eye = eyes.get_node("Right")
	oval_eye = left_eye.polygon
	mouth = FlatPolygon2D.new()
	mouth.color = YAWN_SHADOW
	mouth.hide()
	breathing.add_child(mouth)
	mouth_mid = FlatPolygon2D.new()
	mouth_mid.color = YAWN_CAVITY_MID
	mouth.add_child(mouth_mid)
	mouth_tongue = FlatPolygon2D.new()
	mouth_tongue.color = YAWN_PINK
	mouth.add_child(mouth_tongue)
	mouth_highlight = FlatPolygon2D.new()
	mouth_highlight.color = YAWN_TONGUE_HI
	mouth_highlight.hide()
	mouth.add_child(mouth_highlight)
	turn_details = TurnDetails.new()
	turn_details.actor = self
	breathing.add_child(turn_details)
	props = Props.new()
	props.actor = self
	add_child(props)
	bubble_drawer = BubbleDrawer.new()
	add_child(bubble_drawer) # After the native body: same foreground order as source.
	super._ready()
	if spatial != null and spatial.diagnostics and "--dtm-spatial-fallback" in OS.get_cmdline_user_args():
		use_adobe_idle = false
		use_adobe_reactions = false

func uses_authored_idle() -> bool:
	return use_adobe_idle and not asleep and reaction == Reaction.NONE

func uses_authored_reaction() -> bool:
	return use_adobe_idle and use_adobe_reactions and not asleep and AUTHORED_REACTIONS.has(reaction)

func uses_authored_visual() -> bool:
	return uses_authored_idle() or uses_authored_reaction()

func _displayed_idle_scale() -> Vector2:
	return breathing.scale if uses_authored_idle() and visual != null else _fallback_body_scale()

func _displayed_yawn_aperture() -> float:
	if uses_authored_idle() and visual != null:
		return eyes.scale.y
	return super._displayed_yawn_aperture()

func _fallback_body_scale() -> Vector2:
	var handoff := _idle_handoff_weight() if asleep and reaction == Reaction.NONE else 0.0
	if handoff > 0.0:
		var correction: Vector2 = idle_handoff.display_scale - idle_handoff.scale
		return body_scale + correction * handoff
	return body_scale

func _entry_pose() -> Dictionary:
	if visual != null and visual.visible:
		return {"sx":breathing.scale.x,"sy":breathing.scale.y,"roll":breathing.rotation,"eye":eyes.scale.y,"left":eyes.scale.y*left_eye.scale.y,"right":eyes.scale.y*right_eye.scale.y,"gx":eyes.position.x,"gy":eyes.position.y}
	var fallback_scale := _fallback_body_scale()
	return {"sx":fallback_scale.x,"sy":fallback_scale.y,"roll":body_angle,"eye":maxf(2.0/21,eye_open),"left":maxf(2.0/21,eye_open*(.5 if reaction == Reaction.SERIOUSLY else 1)),"right":maxf(2.0/21,eye_open),"gx":gaze.x,"gy":-113+gaze.y}

func begin_reaction(which: int,touch: Vector2) -> void:
	pending_entry = _entry_pose()
	visual_reaction = Reaction.NONE
	super.begin_reaction(which,touch)
	pending_entry = {}

func _start_reaction_visual() -> void:
	var name: String = AUTHORED_REACTIONS[reaction]
	var animation := player.get_animation(name)
	var entry := pending_entry if not pending_entry.is_empty() else _entry_pose()
	var exit_phase := fposmod(clock-elapsed+float(DURATIONS[reaction]),3)
	var idle := player.get_animation("breathe")
	for track in range(animation.get_track_count()):
		var path := str(animation.track_get_path(track))
		var values: Array = reaction_templates[name][track]
		for key in range(values.size()):
			var value: float = values[key]
			if (path == "Breathing:rotation" and reaction in [Reaction.SIDE_EYE,Reaction.SLIDE,Reaction.JUMP,Reaction.RUN]) or (path == "Breathing/Eyes:position:x" and reaction in [Reaction.SIDE_EYE,Reaction.SLIDE]): value *= direction
			animation.bezier_track_set_key_value(track,key,value)
		var first: float = values[0]
		var last: float = values[-1]
		match path:
			"Breathing:scale:x":
				first = entry.sx
				last = idle.bezier_track_interpolate(0,exit_phase)
			"Breathing:scale:y":
				first = entry.sy
				last = idle.bezier_track_interpolate(1,exit_phase)
			"Breathing:rotation": first = entry.roll
			"Breathing/Eyes:scale:y": first = entry.eye/(.08 if reaction == Reaction.JUMP and blink_remaining > 0 else 1.0)
			"Breathing/Eyes/Left:scale:y": first = entry.left/(.08 if blink_remaining > 0 else 1.0)
			"Breathing/Eyes/Right:scale:y": first = entry.right/(.08 if blink_remaining > 0 else 1.0)
			"Breathing/Eyes:position:x": first = entry.gx
			"Breathing/Eyes:position:y": first = entry.gy
		animation.bezier_track_set_key_value(track,0,first)
		animation.bezier_track_set_key_value(track,values.size()-1,last)
	visual_reaction = reaction
	player.play(name)

func _set_exit_eye_targets() -> void:
	var animation := player.get_animation(AUTHORED_REACTIONS[reaction])
	for track in range(animation.get_track_count()):
		var path := str(animation.track_get_path(track))
		var last := animation.track_get_key_count(track)-1
		match path:
			"Breathing/Eyes:scale:y": animation.bezier_track_set_key_value(track,last,1.0 if reaction == Reaction.JUMP else (2.0/21 if blink_remaining > 0 else 1.0))
			"Breathing/Eyes:position:x": animation.bezier_track_set_key_value(track,last,idle_gaze.x)
			"Breathing/Eyes:position:y": animation.bezier_track_set_key_value(track,last,-113+idle_gaze.y)
			"Breathing/Eyes/Left:scale:y", "Breathing/Eyes/Right:scale:y": animation.bezier_track_set_key_value(track,last,1.0)

func contains_touch(point: Vector2) -> bool:
	if not uses_authored_visual() or visual == null or breathing == null or idle_outline.size() != 80 or not visual.is_visible_in_tree():
		return super.contains_touch(point)
	# InputEvent positions are viewport coordinates. Use exactly the transform
	# that displays the resting artwork, including parent/canvas transforms.
	var displayed := breathing.get_global_transform_with_canvas()
	if is_zero_approx(displayed.determinant()):
		return false
	if box_amount > 0:
		var actor_transform := get_global_transform_with_canvas()
		var prop_hit := _box_hit(actor_transform.affine_inverse()*point)
		if prop_hit != BoxHit.EXPOSED:
			return prop_hit == BoxHit.PEEK
	var local := displayed.affine_inverse()*point
	# Godot's ray test can return a false positive far outside the polygon at
	# particular rolls. Reject points outside its exact inclusive bounds first.
	if local.x < outline_bounds.position.x or local.x > outline_bounds.end.x or local.y < outline_bounds.position.y or local.y > outline_bounds.end.y:
		return false
	# Count horizontal crossings in local space. Using scalar arithmetic here
	# avoids the engine polygon helper's near-vertex ray intersection error.
	var inside := false
	var previous := idle_outline[-1]
	for vertex in idle_outline:
		if (vertex.y > local.y) != (previous.y > local.y):
			var crossing := vertex.x + (previous.x - vertex.x) * (local.y - vertex.y) / (previous.y - vertex.y)
			if local.x < crossing:
				inside = not inside
		previous = vertex
	return inside

func _update_pose() -> void:
	display_pose = null
	super._update_pose()
	if visual == null:
		return
	left_eye.scale = Vector2.ONE
	right_eye.scale = Vector2.ONE
	left_eye.show()
	right_eye.show()
	eyes.visible = true
	eyes.modulate = Color.WHITE
	turn_details.visible = uses_authored_reaction() and reaction == Reaction.TURN
	if turn_details.visible:
		turn_details.queue_redraw()
	visual.visible = uses_authored_visual()
	visual.position = body_position
	visual.rotation = 0
	if uses_authored_reaction():
		if visual_reaction != reaction: _start_reaction_visual()
		_set_exit_eye_targets()
		player.seek(elapsed,true)
		if reaction in MODEL_EYE_REACTIONS:
			eyes.position = Vector2(gaze.x,-113+gaze.y)
			eyes.scale.y = maxf(2.0/21,eye_open)
		if reaction == Reaction.TURN:
			left_eye.scale.x = 1.0-.8*turn_amount
			right_eye.scale.x = left_eye.scale.x
			eyes.modulate.a = 1.0-turn_amount
			eyes.visible = turn_amount < .97
		if reaction in [Reaction.BLINK,Reaction.SQUISH]: eyes.position = Vector2(gaze.x,-113+gaze.y)
		if reaction == Reaction.SQUISH: eyes.scale.y = maxf(2.0/21,eye_open)
		if reaction == Reaction.JUMP:
			eyes.scale.y = maxf(2.0/21,eyes.scale.y*(.08 if blink_remaining > 0 else 1.0))
		if reaction == Reaction.SERIOUSLY:
			# Compose natural blink once, then enforce the original 2px minimum
			# on each final eye, rather than halving an already closed parent.
			eyes.scale.y = 1
			var blink_factor := .08 if blink_remaining > 0 else 1.0
			left_eye.scale.y = maxf(2.0/21,left_eye.scale.y*blink_factor)
			right_eye.scale.y = maxf(2.0/21,right_eye.scale.y*blink_factor)
	else:
		visual_reaction = Reaction.NONE
		if player.current_animation != "breathe": player.play("breathe")
		if spatial != null and spatial.walking:
			player.seek(0.0, true)
			breathing.scale = body_scale
		else:
			player.seek(fposmod(clock,3),true)
			breathing.scale = breathing.scale.lerp(STRETCH_SCALE, _stretch_strength())
			breathing.scale = (breathing.scale + idle_scale_offset) * idle_scale_factor
			var handoff := _idle_handoff_weight()
			if handoff > 0.0:
				breathing.scale = breathing.scale.lerp(idle_handoff.display_scale, handoff)
		breathing.rotation = body_angle
		eyes.position = Vector2(gaze.x,-113+gaze.y)
		if active_idle == SpecialIdle.STRETCH:
			eyes.visible = eye_open > 0.0
			eyes.scale.y = eye_open
		else:
			eyes.scale.y = maxf(2.0/21,eye_open)
	continuity.sample(self)
	markers.sample(self)
	_update_eye_shapes()
	if uses_authored_reaction() and _startled_active():
		var left := _startled_aperture(eyes.scale.y * left_eye.scale.y)
		var right := _startled_aperture(eyes.scale.y * right_eye.scale.y)
		eyes.scale.y = 1.0
		left_eye.visible = left > 0.0
		right_eye.visible = right > 0.0
		left_eye.scale.y = maxf(0.001, left)
		right_eye.scale.y = maxf(0.001, right)
	mouth.visible = not yawn_mouth.is_empty()
	if mouth.visible:
		var opening := _yawn_opening_ratio(yawn_mouth)
		mouth.polygon = yawn_mouth
		mouth_mid.polygon = _yawn_cavity_mid_polygon(yawn_mouth, opening)
		mouth_tongue.polygon = _yawn_tongue_polygon(yawn_mouth)
		mouth_tongue.visible = not mouth_tongue.polygon.is_empty()
		var hi := _yawn_highlight_polygon(opening)
		mouth_highlight.polygon = hi
		mouth_highlight.visible = not hi.is_empty()
	props.visible = uses_authored_visual() and (sign_amount > 0 or box_amount > 0)
	if props.visible:
		props.queue_redraw()
	if bubble_drawer != null:
		bubble_drawer.visible = uses_authored_visual()
		bubble_drawer.queue_redraw()
	if attachments != null:
		attachments.sync()

func _update_eye_shapes() -> void:
	var contact := display_pose.contact if display_pose != null else contact_squint
	var hum := display_pose.hum if display_pose != null else humming_squint
	if hum > 0.0 or contact > 0.0:
		var shape := PackedVector2Array()
		var radius := Vector2(13.5, 21.0)
		for point in oval_eye:
			shape.append(_eye_shape_point(point / radius, hum, contact) * radius)
		left_eye.polygon = shape
		right_eye.polygon = shape
		eyes_morphed = true
	elif eyes_morphed:
		left_eye.polygon = oval_eye
		right_eye.polygon = oval_eye
		eyes_morphed = false

func _draw() -> void:
	if visual == null or not uses_authored_visual() or font == null:
		if visual != null:
			visual.hide()
		super._draw()
		return
	visual.show()
	if spatial == null:
		_draw_intro(self)
		_draw_ground_shadow(self)
	if spike_extension > 0.0:
		draw_set_transform(visual.position, breathing.rotation, breathing.scale)
		_draw_puffer_spikes(idle_outline)
	if touch_flash > 0 and reaction != Reaction.TURN:
		draw_set_transform(visual.position,breathing.rotation,breathing.scale)
		for side in [-1.0,1.0]:
			draw_line(Vector2(side*136,-143),Vector2(side*(136+13*touch_flash),-151),Color(MUTED,touch_flash),3,true)
		draw_set_transform(Vector2.ZERO)
