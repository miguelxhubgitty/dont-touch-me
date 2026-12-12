extends Control
## An earned object takes the stage. This control owns presentation only.
const RoomTheme := preload("res://scripts/room_ui_theme.gd")
const GOLD := Color("ffce83")
const PEACH := Color("f39e76")
const MINT := Color("afd4c0")
const PAPER := Color("fff6e5")
const END := 1.44
const REVEAL_BEAT := 0.27
var pending_cue := ""

var book
var hud
var badge: Label
var title: Label
var detail: Label
var prize: Label
var use_now: Button
var later: Button
var read: Button
var row := HBoxContainer.new()
var art: Texture2D
var elapsed := 0.0
var current := ""
var reward := ""
var chime := AudioStreamPlayer.new()
var origin: Control

func setup(observer) -> void:
	book = observer
	hud = book.settings.get_parent()
	name = "RewardReveal"
	theme = hud.skin
	hide()
	hud.add_child(self)
	z_index = 18
	badge = _line(21, GOLD)
	title = _line(42, PAPER)
	prize = _line(30, GOLD)
	detail = _line(23, PAPER)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	use_now = book._button(row, "", _use)
	read = book._button(row, "Handbook", _read)
	later = book._button(row, "Later", close)
	for button: Button in [use_now, read, later]:
		button.custom_minimum_size.x = 96
		button.add_theme_font_size_override("font_size", 21)
		var fill := GOLD if button == use_now else PAPER
		button.add_theme_stylebox_override("normal", RoomTheme.surface(fill, 22, 13))
		button.add_theme_stylebox_override("hover", RoomTheme.surface(fill.lightened(0.18), 22, 13))
		var focus := RoomTheme.surface(Color.TRANSPARENT, 24, 0)
		focus.set_border_width_all(3)
		focus.border_color = GOLD
		focus.expand_margin_top = 5
		focus.expand_margin_bottom = 5
		focus.expand_margin_left = 4
		focus.expand_margin_right = 4
		button.add_theme_stylebox_override("focus", focus)
	add_child(chime)
	chime.bus = "CharacterSFX"
	chime.volume_db = -9
	chime.stream = _answer()
	resized.connect(_layout)
	set_process(false)

func _line(font_size: int, ink: Color) -> Label:
	var label := RoomTheme.heading("", font_size)
	add_child(label)
	label.size.x = 612
	if font_size == 23:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", ink)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

func present(id: String, summary: bool) -> void:
	current = id
	reward = book.REWARDS.get(id, "")
	origin = get_viewport().gui_get_focus_owner()
	art = book.m3.expanded.picture(id)
	badge.text = "NEW DISCOVERY"
	title.text = book.NOTES[id][0]
	detail.text = book.NOTES[id][2]
	prize.text = "Added to your Handbook"
	use_now.hide()
	read.text = "See discovery"
	if id == book.HUMMING:
		badge.text = "OUR FIRST TUNE    ·    1 OF 2"
		prize.text = "Activities unlocked"
		detail.text = "Three little bobs! Now you can play together."
		use_now.text = "Choose a tune"
		use_now.show()
	if not reward.is_empty():
		var items = book.customization
		art = book.AssetCatalog.resolve(items.catalog.item(reward).asset_id).get("texture")
		prize.text = items.display_name(reward) + "  ·  Yours to keep"
		if id == book.DUET:
			badge.text = "OUR FIRST TUNE    ·    2 OF 2"
			detail.text = "You answered each other. Give the table a spot for tea."
			use_now.text = "Place now"
			use_now.visible = items.available_to_place(reward) > 0 and items.can_change()
			if not use_now.visible:
				detail.text = "You answered each other. Find your table in Room."
		else:
			detail.text = "You spotted a sleepy moment." if id == book.SLEEPING else "You caught the whole stretch!"
			var slot: String = items.catalog.item(reward).slot
			var previous: String = items.data.equipped.get(slot, "")
			if not previous.is_empty():
				detail.text += " Wearing " + items.display_name(previous) + "."
			use_now.text = "Wear now"
			use_now.visible = previous != reward and items.can_change()
	if summary:
		badge.text = "NEW IN YOUR HANDBOOK"
		if book.new_notes.size() > 1:
			read.text = "See all (%d)" % book.new_notes.size()
	position = Vector2.ZERO
	size = get_viewport_rect().size
	elapsed = END if hud.reduce_motion else 0.0
	move_to_front()
	show()
	_layout()
	_layout.call_deferred()
	_lock_focus()
	var sound = book.actor.room_sound
	pending_cue = ""
	if book.focused and sound.audible():
		var cue := "discovery.found"
		if not reward.is_empty():
			cue = "reward.reveal"
		elif id == book.HUMMING:
			cue = "achievement"
		if sound.events.has(cue) and not sound.events[cue].streams.is_empty():
			pending_cue = cue
			_sound_beat()
		else:
			chime.play() # The original score includes its own pickup.
	set_process(true)
	queue_redraw()

func _lock_focus() -> void:
	var buttons := row.get_children().filter(func(child): return child.visible)
	for i in range(buttons.size()):
		var button: Button = buttons[i]
		button.focus_next = button.get_path_to(buttons[(i + 1) % buttons.size()])
		button.focus_previous = button.get_path_to(buttons[i - 1])
		button.focus_neighbor_left = button.focus_previous
		button.focus_neighbor_right = button.focus_next
		button.focus_neighbor_top = button.focus_previous
		button.focus_neighbor_bottom = button.focus_next
	buttons[0].grab_focus()

func _layout() -> void:
	if not visible:
		return
	var center := size * 0.5
	var width := minf(size.x - 36.0, 612.0)
	var compact := size.x < 540
	for button in row.get_children():
		button.add_theme_font_size_override("font_size", 18 if compact else 21)
		button.custom_minimum_size.x = 72 if compact else 96
	title.add_theme_font_size_override("font_size", 36 if compact else 42)
	prize.add_theme_font_size_override("font_size", 23 if compact else 30)
	detail.add_theme_font_size_override("font_size", 19 if compact else 23)
	var radius := _radius()
	var y := center.y - 20.0
	for label: Label in [badge, title, detail, prize]:
		label.size.x = width
		label.size.y = label.get_minimum_size().y
		label.position.x = center.x - label.size.x * 0.5
	badge.position.y = y - radius - 108
	title.position.y = y - radius - 78
	prize.position.y = y + radius + 16
	detail.position.y = prize.position.y + 45
	row.reset_size()
	row.position = Vector2(center.x - row.size.x / 2.0, detail.position.y + 76)

func _radius() -> float:
	return clampf((size.y - 369) * 0.47, 72.0, minf(162.0, size.x * 0.29))

func close() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	pending_cue = ""
	book.actor.room_sound.stop_result()
	chime.stop()
	book.acknowledge([current])
	book.m3._sync_hint()
	if origin != null and origin.is_visible_in_tree() and origin.focus_mode != FOCUS_NONE:
		origin.grab_focus()
	else:
		book.handbook.grab_focus()

func _read() -> void:
	close()
	book.m3._open_book("Discoveries", current, book.handbook)

func _use() -> void:
	close()
	if current == book.HUMMING:
		book.actor.companion.activities.pressed.emit()
	elif current == book.DUET:
		book.actor.spatial.furniture._choose(reward)
	elif book.customization.equip(reward) == 0:
		book.show_notice("Wearing " + book.customization.display_name(reward))
	else:
		book.show_notice("Couldn’t change outfits. Your item is in Wardrobe.")

func _sound_beat() -> void:
	if not pending_cue.is_empty() and elapsed >= REVEAL_BEAT:
		book.actor.room_sound.play(pending_cue)
		pending_cue = ""

func _process(delta: float) -> void:
	if not book.focused or not book.actor.room_sound.audible():
		pending_cue = ""
		book.actor.room_sound.stop_result()
		chime.stop()
	if not book.focused or elapsed >= END:
		return
	elapsed = minf(END, elapsed + delta)
	_sound_beat()
	queue_redraw()

# A pickup and an answering fifth with a soft octave tail. Envelopes start and end at zero.
static func _answer() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var frames := int(1.35 * sound.mix_rate)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / sound.mix_rate
		var wave := 0.0
		for j in range(3):
			var age: float = t - [0.04, 0.27, 0.45][j]
			if age < 0.0:
				continue
			var phase: float = TAU * [392.0, 587.33, 783.99][j] * age
			var decay := exp(-age * (6.3 if j == 2 else 9.0))
			var env := minf(1.0, age * 100) * decay * minf(1.0, (1.35 - t) * 18)
			wave += env * (sin(phase) + 0.22 * sin(2.01 * phase) * decay)
		pcm.encode_s16(i * 2, roundi(wave * 9900.0))
	sound.data = pcm
	return sound

func _draw() -> void:
	var center := size * 0.5 - Vector2(0, 20)
	var r := _radius()
	var t := elapsed
	var open := smoothstep(0.0, 0.18, t)
	var spring := smoothstep(0.18, 0.45, t)
	var settle := smoothstep(0.45, 0.72, t)
	var bloom := smoothstep(REVEAL_BEAT, 0.81, t)
	draw_rect(Rect2(Vector2.ZERO, size), Color("30251f", 0.68 + 0.22 * open))
	# Soft pools of light, an opening iris, then a small recoil on the downbeat.
	for i in range(12, 0, -1):
		draw_circle(center, r * (1.0 + i * 0.13), Color(GOLD, 0.012 * open))
	var spread := 0.22 - 0.09 * open + spring * 0.93 - settle * 0.06
	draw_circle(center, r * spread, PAPER, true, -1, true)
	draw_arc(center, r * spread + 6, 0, TAU, 108, GOLD, 2.0, true)
	if bloom > 0.0 and bloom < 1.0:
		draw_arc(center, r * (0.54 + bloom * 0.96), 0, TAU, 108, Color(GOLD, 1.0 - bloom), 3, true)
	for i in range(18):
		var burst := smoothstep(0.28 + 0.027 * (i % 4), 1.17 + 0.054 * (i % 5), t)
		var angle := TAU * i / 18.0 + 0.2 * burst
		var ray := Vector2.from_angle(angle)
		if absf(ray.y) > 0.75:
			continue
		var ink: Color = [GOLD, MINT, PEACH][i % 3]
		var point := center + ray * r * (0.81 + burst * (0.52 + (i % 3) * 0.18))
		var flourish := 0.45 * burst + sin(PI * burst)
		if i % 2 == 0:
			_star(point, flourish * r * 0.099, ink)
		elif flourish > 0:
			draw_line(point, point + ray * r * 0.1 * flourish, ink, 4 * flourish, true)
	if art != null and spring > 0:
		var scale_up := 1.18 * spring - 0.18 * settle
		var lift := 0.36 * (1.0 - spring) - 0.09 * (spring - settle)
		var extent := art.get_size()
		extent *= r * 1.35 / maxf(extent.x, extent.y)
		draw_set_transform(center + Vector2(0, r * lift), -0.27 * (1.0 - spring) + 0.09 * (spring - settle), Vector2.ONE * scale_up)
		if current == book.HUMMING:
			_humming(r, t)
		else:
			draw_texture_rect(art, Rect2(-extent / 2, extent), false)
		draw_set_transform(Vector2.ZERO)
	if t > 0.45:
		var stamp := smoothstep(0.45, 0.55, t) + 0.24 * sin(PI * smoothstep(0.45, 0.72, t))
		var point := center + Vector2(0.69, 0.69) * r
		draw_circle(point, 28 * stamp, PAPER, true, -1, true)
		draw_circle(point, 24 * stamp, Color("407464"), true, -1, true)
		draw_polyline(PackedVector2Array([point + Vector2(-12, 0) * stamp, point + Vector2(-3, 9) * stamp,
			point + Vector2(13, -9) * stamp]), PAPER, 5 * stamp, true)

# A clean, scalable version of the small Handbook icon. Three bobs echo the observation.
func _humming(r: float, t: float) -> void:
	var beat := clampf((t - 0.36) / 1.08, 0.0, 1.0)
	var bob := sin(beat * 3.0 * PI) ** 2
	var body := PackedVector2Array()
	var eye := PackedVector2Array()
	for i in range(72):
		var angle := TAU * i / 72.0
		var y := sin(angle)
		body.append(r * Vector2(0.56 * cos(angle) * (1.0 + 0.18 * y),
			0.11 + y * (0.48 if y < 0 else 0.36) - 0.069 * bob))
	draw_colored_polygon(body, RoomTheme.INK)
	for side in [-1, 1]:
		eye.clear()
		for i in range(13):
			var x := i / 6.0 - 1.0
			eye.append(r * Vector2(0.18 * side + x * 0.063, 0.02 - x * x * 0.054 - 0.069 * bob))
		draw_polyline(eye, PAPER, r * 0.032, true)
	for i in range(2):
		var point := r * Vector2(0.31 + i * 0.22, -0.39 - i * 0.14 - 0.045 * sin(TAU * beat))
		var ink := Color("995430") if i == 0 else Color("47756b")
		draw_circle(point, r * 0.048, ink, true, -1, true)
		draw_polyline(PackedVector2Array([point + r * Vector2(0.032, 0),
			point + r * Vector2(0.032, -0.18), point + r * Vector2(0.12, -0.15)]), ink, r * 0.027, true)

func _star(point: Vector2, radius: float, ink: Color) -> void:
	# Build around the origin. Tiny world-space points can collapse during triangulation.
	if radius < 1.0:
		return
	var points := PackedVector2Array()
	for j in range(8):
		points.append(Vector2.from_angle(TAU * j / 8) * (9.0 if j % 2 == 0 else 2.52))
	draw_set_transform(point, 0.0, Vector2.ONE * radius / 9.0)
	draw_colored_polygon(points, ink)
	draw_set_transform(Vector2.ZERO)
