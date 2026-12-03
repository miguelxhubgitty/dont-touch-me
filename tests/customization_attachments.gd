extends SceneTree
## Customization C1 (plans/customization.md): one placeholder hat on the head slot, checked
## through every reaction and special idle in the authored and fallback renderers.
## Headless: geometry, rules and hit tests. Rendered: also writes one review board PNG.

const Game := preload("res://main.tscn")
const ManualBlob := preload("res://tests/manual_blob.gd")
const IdleFixture := preload("res://tests/idle_fixture.gd")
const Blob := preload("res://scripts/blob.gd")
const HAT := "wear-hat-demo"
const SEAT_TOLERANCE := 10.0 # px: the hat's base stays this close to the body's top edge
const CELL := Vector2i(160, 284)
const SAMPLES := 12

var audio_cleanup = preload("res://tests/audio_test_cleanup.gd").new()
var failures := 0
var checks := 0
var rendered := false
var board_cells: Array[Image] = []
var worst_seat := 0.0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func make_actor(authored: bool) -> Array:
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	view.size_2d_override = Vector2i(720, 1280)
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.handle_input_locally = true
	root.add_child(view)
	var actor = Game.instantiate()
	var free_jump: bool = actor.free_jump_enabled
	actor.set_script(ManualBlob)
	actor.free_jump_enabled = free_jump
	actor.use_adobe_idle = authored
	actor.use_adobe_reactions = authored
	view.add_child(actor)
	actor.get_node("SoundHUD").hide()
	actor.intro_alpha = 0
	actor.audio_manager.muted = true
	actor.rng.seed = 9
	actor.idle_rng.seed = 9
	actor.next_idle_at = INF
	actor.advance(1.0 / 60)
	return [view, actor]

## World position of a body-local point for the renderer that is currently shown.
func to_world(actor, local: Vector2) -> Vector2:
	if actor.uses_authored_visual():
		return actor.breathing.get_global_transform() * local
	return (local * actor._fallback_body_scale()).rotated(actor.body_angle) + actor.body_position

## Distance from the hat's anchor to the body's top edge, measured along the body's up axis.
func seat_error(actor) -> float:
	var top: Vector2 = actor.attachments.anchor("head")
	for step in range(0, int(SEAT_TOLERANCE * 4) + 1):
		var d := step * 0.5
		for sign in [1.0, -1.0]:
			var inside: bool = actor.contains_touch(to_world(actor, top + Vector2(0, sign * d + 1.0)))
			var outside: bool = not actor.contains_touch(to_world(actor, top + Vector2(0, sign * d - 1.0)))
			if inside and outside:
				return d
	return INF

func inspect(actor, label: String) -> void:
	var alpha: float = actor.attachments.opacity()
	var sprite = actor.attachments.equipped.head.sprite
	if actor.box_amount > 0.0:
		check(alpha == 0.0, label + ": hidden while the box is up")
	if actor.spike_extension > 0.0:
		check(alpha == 0.0, label + ": hidden while Puffer-huff spikes are out")
	if actor.turn_amount >= 0.97:
		check(alpha == 0.0, label + ": hidden when fully turned")
	if sprite != null:
		check(sprite.visible == (alpha > 0.0) and is_equal_approx(sprite.modulate.a, alpha), label + ": authored sprite follows the rules")
		check(sprite.get_parent() == actor.visual and sprite.get_index() > actor.breathing.get_index(), label + ": rigid hat sits beside Breathing, in front of the body")
		check(sprite.scale.is_equal_approx(actor.attachments.equipped.head.fit.scale), label + ": rigid hat keeps its own scale")
	if actor.attachments.equipped.head.fit.mode == "rigid":
		var placed: Transform2D = actor.attachments.placement("head", actor.attachments.fallback_body())
		check(placed.get_scale().is_equal_approx(actor.attachments.equipped.head.fit.scale), label + ": rigid placement ignores squash and stretch")
	if alpha > 0.0 and actor.reaction != Blob.Reaction.RUN:
		var error := seat_error(actor)
		worst_seat = maxf(worst_seat, error if is_finite(error) else 999.0)
		check(error <= SEAT_TOLERANCE, "%s: hat seated on the head (off by %.1f px)" % [label, error])

## The hat must not change where a touch lands.
func hits_unchanged(actor, label: String) -> void:
	var with_hat := []
	var points := []
	for x in range(0, 721, 45):
		for y in range(300, 1081, 45):
			points.append(Vector2(x, y))
	for point in points:
		with_hat.append(actor.contains_touch(point))
	actor.unequip_attachment("head")
	var same := true
	for i in points.size():
		same = same and actor.contains_touch(points[i]) == with_hat[i]
	check(same, label + ": hit test identical with and without the hat")
	check(actor.equip_attachment("head", HAT), label + ": re-equip")

func capture(view: SubViewport, actor) -> void:
	if not rendered:
		return
	actor.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
	board_cells.append(image)

func run() -> void:
	audio_cleanup.attach(self)
	rendered = DisplayServer.get_name() != "headless"
	for authored in [true, false]:
		var label := "authored" if authored else "fallback"
		var pair := make_actor(authored)
		var view: SubViewport = pair[0]
		var actor = pair[1]
		check(actor.attachments == null and actor.find_children("Attachment_*", "", true, false).is_empty(), label + ": nothing attached until equipped")
		check(not actor.equip_attachment("head", "no-such-asset"), label + ": unknown asset refused")
		check(not actor.equip_attachment("tail", HAT), label + ": unknown slot refused")
		check(actor.attachments == null, label + ": refused equips leave nothing behind")
		check(actor.equip_attachment("head", HAT), label + ": placeholder hat equips")
		check(actor.attachments.equipped.head.fit.mode == "rigid", label + ": hats default to rigid")
		check(actor.attachments.equipped.head.sprite.get_parent() == actor.visual, label + ": rigid hat node sits beside Breathing")
		check(actor.visual.visible == authored, label + ": " + ("authored visual shows the node" if authored else "authored visual hidden; the hat is drawn by the fallback"))
		actor._update_pose()
		inspect(actor, label + " rest")
		hits_unchanged(actor, label + " rest")
		await capture(view, actor)
		for which in Blob.DURATIONS:
			var name: String = Blob.Reaction.keys()[which]
			actor.anchor = Vector2(actor.last_size.x * 0.5, actor.last_size.y * 0.58)
			actor.reaction = Blob.Reaction.NONE
			actor._update_pose()
			actor.begin_reaction(which, actor.body_position + Vector2(-20, -70))
			var duration: float = Blob.DURATIONS[which]
			for n in range(SAMPLES):
				actor.advance(duration / SAMPLES)
				inspect(actor, "%s %s %d/%d" % [label, name, n + 1, SAMPLES])
				if n == SAMPLES / 2 - 1:
					hits_unchanged(actor, "%s %s" % [label, name])
					await capture(view, actor)
			actor.advance(0.2)
			actor.jump_returning = false
		view.free()
		# Special idles on fresh actors, armed through the existing idle fixture.
		var idles := {"STRETCH": 4.5, "HUMMING": 4.5, "YAWN": 9.9, "MICROSLEEP": 12.6, "FIGHTING_SLEEP": 12.6}
		for idle in idles:
			pair = make_actor(authored)
			view = pair[0]
			actor = pair[1]
			actor.equip_attachment("head", HAT)
			IdleFixture.arm(actor, Blob.SpecialIdle[idle], idles[idle])
			while actor.active_idle != Blob.SpecialIdle[idle] and actor.idle_time < 30.0:
				actor.advance(1.0 / 60)
			check(actor.active_idle == Blob.SpecialIdle[idle], "%s %s starts" % [label, idle])
			var length: float = Blob.IDLE_DURATIONS[Blob.SpecialIdle[idle]]
			for n in range(SAMPLES):
				actor.advance(length / SAMPLES)
				inspect(actor, "%s %s %d/%d" % [label, idle, n + 1, SAMPLES])
				if n == SAMPLES / 2 - 1:
					await capture(view, actor)
			view.free()
		pair = make_actor(authored)
		view = pair[0]
		actor = pair[1]
		actor.equip_attachment("head", HAT)
		actor.advance(18.0)
		check(actor.asleep, label + " asleep")
		inspect(actor, label + " asleep")
		await capture(view, actor)
		IdleFixture.arm(actor, Blob.SpecialIdle.SLEEP_TWITCH, 23.4)
		actor.advance(5.38)
		for n in range(SAMPLES):
			actor.advance(0.54 / SAMPLES)
			inspect(actor, "%s SLEEP_TWITCH %d/%d" % [label, n + 1, SAMPLES])
		await capture(view, actor)
		actor.unequip_attachment("head")
		check(actor.attachments == null and actor.find_children("Attachment_*", "", true, false).is_empty(), label + ": unequip removes everything")
		view.free()
	await fit_settings()
	print("Attachment checks: %d, failures: %d, worst seat error: %.1f px" % [checks, failures, worst_seat])
	if rendered and not board_cells.is_empty():
		save_board()
	await audio_cleanup.finish(self, 1 if failures else 0)

## One review board: authored states on the top rows, fallback below, same order.
func save_board() -> void:
	var columns := 13
	var rows := ceili(board_cells.size() / float(columns))
	var board := Image.create(columns * CELL.x, rows * CELL.y, false, Image.FORMAT_RGBA8)
	board.fill(Color.WHITE)
	for i in board_cells.size():
		board_cells[i].convert(Image.FORMAT_RGBA8)
		board.blit_rect(board_cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i((i % columns) * CELL.x, (i / columns) * CELL.y))
	DirAccess.make_dir_recursive_absolute("res://test-output/customization-c1")
	var path := "res://test-output/customization-c1/review-board.png"
	board.save_png(path)
	print("REVIEW_BOARD %s %dx%d cells=%d" % [ProjectSettings.globalize_path(path), board.get_width(), board.get_height(), board_cells.size()])

## Per-accessory fit and data-driven slots: offset, scale, rotation and pivot are applied around
## the pivot, deform follows the body's squash, and moving a slot anchor in data moves the item.
func fit_settings() -> void:
	var Catalog = Blob.Attachments.AssetCatalog
	var hat: Dictionary = Catalog._assets["wear-hat-demo"].duplicate(true)
	hat.fit = {"slot": "head", "mode": "deform", "offset": [6, -9], "scale": [0.9, 0.81], "rotation_degrees": 9}
	Catalog._assets["test-hat-deform"] = hat
	var bad: Dictionary = hat.duplicate(true)
	bad.fit.mode = "floppy"
	Catalog._assets["test-hat-bad-mode"] = bad
	var wrong_slot: Dictionary = hat.duplicate(true)
	wrong_slot.fit.slot = "face"
	Catalog._assets["test-hat-wrong-slot"] = wrong_slot
	for authored in [true, false]:
		var label := "authored" if authored else "fallback"
		var pair := make_actor(authored)
		var actor = pair[1]
		check(not actor.equip_attachment("head", "test-hat-bad-mode"), label + ": unknown fit mode refused")
		check(not actor.equip_attachment("head", "test-hat-wrong-slot"), label + ": item for another slot refused")
		check(actor.equip_attachment("head", "test-hat-deform"), label + ": deform hat equips")
		var item: Dictionary = actor.attachments.equipped.head
		if authored:
			check(item.sprite.get_parent() == actor.breathing, label + ": deform hat inherits the Breathing transform")
		actor.begin_reaction(Blob.Reaction.FLATTEN, actor.body_position)
		actor.advance(Blob.DURATIONS[Blob.Reaction.FLATTEN] * 0.5)
		var body: Transform2D = actor.attachments.fallback_body()
		var placed: Transform2D = actor.attachments.placement("head", body)
		var expected_pivot: Vector2 = body * (actor.attachments.anchor("head") + Vector2(6, -9))
		check(placed.origin.distance_to(expected_pivot) < 0.01, label + ": offset applied in body space around the pivot")
		var local := Transform2D(deg_to_rad(9), Vector2(0.9, 0.81), 0.0, actor.attachments.anchor("head") + Vector2(6, -9))
		check(placed.is_equal_approx(body * local), label + ": deform = body transform x fit (rotation, scale, offset)")
		check(not placed.get_scale().is_equal_approx(Vector2(0.9, 0.81)), label + ": deform follows the body's squash")
		if authored:
			check(item.sprite.transform.is_equal_approx(actor.attachments.placement("head", Transform2D.IDENTITY)), label + ": sprite uses the same placement")
		# Slot anchors come from data.
		var before: Vector2 = Catalog.slot("neck").anchor
		Catalog._slots["neck"] = {"anchor": [0, -50], "behind_body": false}
		check(Catalog.slot("neck").anchor == Vector2(0, -50) and before != Vector2(0, -50), label + ": slot anchor read from data")
		Catalog._slots["neck"] = {"anchor": [before.x, before.y], "behind_body": false}
		pair[0].free()
