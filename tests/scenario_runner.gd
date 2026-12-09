extends SceneTree
## Deterministic gameplay scenarios (plans/gameplay-scenario-runner.md). Test-only.
## Started by tests/run.ps1 -Scenario; fixtures are JSON files in tests/scenarios/.
## Steps are an allowlist (STEPS below); fixtures cannot call arbitrary code or paths.
## Add a step for a new feature by adding a validator and a handler to STEPS.
## Restarts (plans/gameplay-scenario-runner.md, "Restart scenarios"): a fixture with `restart`
## steps is split into segments, and each segment runs as its own Godot process in the same
## isolated profile, so persistence is checked across real relaunches, not a reload in memory.

const Game := preload("res://main.tscn")
const ManualBlob := preload("res://tests/manual_blob.gd")
const IdleFixture := preload("res://tests/idle_fixture.gd")
const Blob := preload("res://scripts/blob.gd")
const SCENARIO_DIR := "res://tests/scenarios/"
const TICK := 1.0 / 60.0
const MAX_TICKS := 36000 # 10 minutes of game time per step
const MAX_STEPS := 400
const OPS := ["==", "!=", "<", "<=", ">", ">=", "in", "has", "lacks"]
const FIELDS := ["tick", "idle_time", "stage", "special_idle", "asleep", "annoyance", "tier", "streak",
	"reaction", "reaction_active", "elapsed", "body_x", "body_y", "scale_x", "scale_y", "angle",
	"jump_returning", "events", "attachments", "save_probe", "save_notice", "save_files", "saving_enabled", "owned", "equipped", "menu", "wardrobe_entry", "wardrobe_rows", "wardrobe_locked", "intro_visible", "placed", "room_fits", "room_order"]
const ACTIONS := ["ticks", "until", "poke", "arm_idle", "assert", "capture", "viewport", "label", "equip", "unequip",
	"save_probe", "save_wait", "save_fixture", "restart", "own", "wear", "take_off", "settings", "wardrobe_tap", "room_tap"]
## Player inventory steps go through the Customization autoload and are saved, so they are allowed
## only in restart fixtures, whose segments run in their own processes and start from no save.
const Inventory := preload("res://scripts/customization/inventory.gd")
const INVENTORY_ACTIONS := ["own", "wear", "take_off", "wardrobe_tap", "room_tap"]
const SETTINGS_TAPS := ["open", "wardrobe", "room", "back", "close"]
## How a segment ends before the next process starts:
## quit: the window close request a player sends (every node is notified, then a normal exit);
## background: the mobile app is paused, then the OS ends it without further notice;
## kill: the process ends at once (crash or forced stop), nothing else runs.
const RESTART_MODES := ["quit", "background", "kill"]
## Runner-only save section. Real features register their own sections; fixtures cannot name others.
const PROBE := "scenario_probe"
const SAVE_DIR := "res://tests/scenarios/saves/"
const SAVE_FILES := ["save.json", "save.json.tmp", "save.json.previous"]

var audio_cleanup = preload("res://tests/audio_test_cleanup.gd").new()
var render := false
var commit := "unknown"
var out_dir := ""
var view: SubViewport
var actor
var tick := 0
var events: Array[String] = []
var trace: Array[String] = []
var failed := false
## Restart scenarios: the segment this process plays (-1: the parent, which plays nothing itself
## for restart fixtures and launches one process per segment).
var segment := -1
var restart_mode := ""
## The game's SaveStore autoload (autoload names are not script identifiers in a --script run).
var store: Node
var customization: Node

func _initialize() -> void:
	if not profile_is_isolated():
		for child in root.get_children():
			child.free()
		quit(1)
		return
	run.call_deferred()

func fail(message: String) -> void:
	failed = true
	printerr("FAIL: " + message)

func run() -> void:
	audio_cleanup.attach(self)
	store = root.get_node("SaveStore")
	customization = root.get_node("Customization")
	var ids: Array[String] = []
	var repeat := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenarios="):
			for id in arg.trim_prefix("--scenarios=").split(",", false):
				ids.append(id.strip_edges())
		elif arg == "--render":
			render = true
		elif arg.begins_with("--repeat="):
			repeat = clampi(int(arg.trim_prefix("--repeat=")), 1, 9)
		elif arg.begins_with("--commit="):
			commit = arg.trim_prefix("--commit=")
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--segment="):
			segment = clampi(int(arg.trim_prefix("--segment=")), 0, MAX_STEPS)
	if not profile_is_isolated():
		await audio_cleanup.finish(self, 1)
		return
	if render and DisplayServer.get_name() == "headless":
		fail("render mode needs a display; run without --headless")
	if ids.is_empty():
		fail("no scenarios requested")
	if segment >= 0 and (ids.size() != 1 or repeat != 1):
		fail("--segment plays one scenario once")
	# Validate every fixture before any scene loads.
	var fixtures := []
	for id in ids:
		var fixture = load_fixture(id)
		if fixture == null:
			failed = true
		else:
			fixtures.append(fixture)
	if not failed:
		var profile_closed := false
		for fixture in fixtures:
			var traces := []
			for attempt in range(repeat):
				var ok: bool
				if segment >= 0:
					ok = await play(fixture, attempt)
				elif has_restart(fixture):
					ok = play_relaunched(fixture, attempt)
					profile_closed = true
				else:
					if profile_closed:
						clear_save_files()
						store.load_save()
						customization._ready()
						profile_closed = false
					ok = await play(fixture, attempt)
				traces.append("\n".join(trace))
				if not ok:
					break
			if not failed and repeat > 1:
				for attempt in range(1, traces.size()):
					if traces[attempt] != traces[0]:
						fail("%s: run %d differs from run 1 (not deterministic)" % [fixture.id, attempt + 1])
				if not failed:
					print("SCENARIO_DETERMINISTIC %s runs=%d" % [fixture.id, repeat])
	if restart_mode != "" and not failed:
		end_process()
		return
	await audio_cleanup.finish(self, 1 if failed else 0)

func has_restart(fixture: Dictionary) -> bool:
	return fixture.steps.any(func(step): return step.has("restart"))

## Ends this segment's process the way the fixture asked. The next segment's process starts
## from whatever is on disk, exactly as a relaunched game would.
func end_process() -> void:
	match restart_mode:
		"quit":
			root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			await audio_cleanup.finish(self, 0)
		"background":
			root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			OS.kill(OS.get_process_id())
		"kill":
			OS.kill(OS.get_process_id())

## Parent side of a restart fixture: starts from no save files, then runs every segment as a
## separate Godot process (same engine, project, profile and display mode) and checks how each ended.
func play_relaunched(fixture: Dictionary, attempt: int) -> bool:
	trace.clear()
	store.close_profile()
	clear_save_files()
	var segments: int = 1 + fixture.steps.filter(func(step): return step.has("restart")).size()
	for index in segments:
		var args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://")])
		if not render:
			args.append("--headless")
		args.append_array(["--audio-driver", "Dummy", "--script", "res://tests/scenario_runner.gd", "--",
			"--scenarios=" + fixture.id, "--segment=%d" % index, "--commit=" + commit, "--out=" + out_dir])
		if render:
			args.append("--render")
			if "room" in fixture.get("groups", []):
				args.append("--dtm-annoyance-meter")
		var output := []
		var code := OS.execute(OS.get_executable_path(), args, output, true)
		var lines: PackedStringArray = "".join(output).replace("\r\n", "\n").split("\n", false)
		var ended := ""
		for line in lines:
			print(line) # run.ps1 checks these too: FAIL, ERROR and leak lines fail the run.
			if line.begins_with("STEP "):
				trace.append(line)
			elif line.begins_with("SCENARIO_RESTART %s " % fixture.id):
				ended = line.get_slice("mode=", 1)
			elif line.begins_with("SCENARIO_PASS %s " % fixture.id):
				ended = "pass"
		var last := index == segments - 1
		var problem := ""
		if last and (ended != "pass" or code != 0):
			problem = "final segment did not pass (exit %d)" % code
		elif not last and ended == "":
			problem = "segment did not reach its restart step (exit %d)" % code
		elif ended == "quit" and code != 0:
			problem = "quit exited with code %d" % code
		if problem != "":
			print("SCENARIO_FAILED %s segment=%d %s" % [fixture.id, index + 1, problem])
			fail("%s segment %d: %s" % [fixture.id, index + 1, problem])
			return false
	print("SCENARIO_PASS %s run=%d segments=%d (each a separate process)" % [fixture.id, attempt + 1, segments])
	return true

## Removes save files left by an earlier run in this isolated profile (never anywhere else:
## the profile check has already passed), so every run starts as a first launch.
func clear_save_files() -> void:
	for file in save_files():
		DirAccess.remove_absolute("user://" + file)

## Save files in user:// (save.json and the store's backups, temporary and set-aside files), sorted.
func save_files() -> Array:
	var found := []
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with("save.json") and file != "save.json.lock":
			found.append(file)
	found.sort()
	return found

## Refuses to run unless user:// resolves inside the per-run profile created by tests/run.ps1.
func profile_is_isolated() -> bool:
	var root_dir := OS.get_environment("DTM_TEST_PROFILE").replace("\\", "/").trim_suffix("/")
	var user_dir := OS.get_user_data_dir().replace("\\", "/")
	if root_dir == "" or not user_dir.to_lower().begins_with(root_dir.to_lower() + "/"):
		fail("user:// (%s) is not inside the test profile (%s); refusing to touch player data" % [user_dir, root_dir])
		return false
	return true

func load_fixture(id: String):
	if not id.is_valid_identifier():
		fail("invalid scenario id '%s'" % id)
		return null
	var path := SCENARIO_DIR + id + ".json"
	if not FileAccess.file_exists(path):
		fail("unknown scenario '%s'" % id)
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		fail("%s: invalid JSON at line %d: %s" % [id, json.get_error_line(), json.get_error_message()])
		return null
	var data = json.data
	var problem := validate_fixture(data, id)
	if problem != "":
		fail("%s: invalid fixture: %s" % [id, problem])
		return null
	return data

func validate_fixture(data, id: String) -> String:
	if typeof(data) != TYPE_DICTIONARY: return "not a JSON object"
	for key in data:
		if key not in ["id", "version", "description", "groups", "seeds", "viewport", "renderer", "steps"]:
			return "unknown key '%s'" % key
	if data.get("id") != id: return "id must match the file name"
	if data.get("version") != 1.0: return "version must be 1"
	var seeds = data.get("seeds")
	if typeof(seeds) != TYPE_DICTIONARY or seeds.keys().size() != 2 or not is_count(seeds.get("rng"), 0, 2147483647) or not is_count(seeds.get("idle_rng"), 0, 2147483647):
		return "seeds must be {rng, idle_rng} non-negative integers"
	var size = data.get("viewport", [720, 1280])
	if typeof(size) != TYPE_ARRAY or size.size() != 2 or not is_count(size[0], 160, 4096) or not is_count(size[1], 160, 4096):
		return "viewport must be [width, height] between 160 and 4096"
	if data.get("renderer", "authored") not in ["authored", "fallback"]: return "renderer must be authored or fallback"
	var steps = data.get("steps")
	if typeof(steps) != TYPE_ARRAY or steps.is_empty() or steps.size() > MAX_STEPS: return "steps must be a non-empty list of at most %d" % MAX_STEPS
	for index in steps.size():
		var problem := validate_step(steps[index])
		if problem != "":
			return "step %d: %s" % [index + 1, problem]
		if steps[index].has("save_fixture") and (index + 1 == steps.size() or not steps[index + 1].has("restart")):
			return "step %d: save_fixture must be followed by restart (the files are what the next launch finds)" % [index + 1]
		if INVENTORY_ACTIONS.any(func(action): return steps[index].has(action)) and not steps.any(func(step): return step.has("restart")):
			return "step %d: own, wear and take_off are saved, so they need a restart fixture (each segment is its own process)" % [index + 1]
		if steps[index].has("restart") and index + 1 == steps.size():
			return "step %d: restart must be followed by the steps that check the relaunched game" % [index + 1]
	return ""

func is_count(value, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value == floorf(value) and value >= low and value <= high

func validate_step(step) -> String:
	if typeof(step) != TYPE_DICTIONARY: return "not an object"
	var kinds: Array = step.keys().filter(func(key): return key in ACTIONS)
	if kinds.size() != 1: return "needs exactly one action (%s)" % ", ".join(ACTIONS)
	var kind: String = kinds[0]
	for key in step:
		if key != kind and key not in {"until": ["max_ticks"], "poke": ["offset", "input"], "arm_idle": ["at"], "equip": ["slot"], "own": ["expect"], "wear": ["expect"], "take_off": ["expect"]}.get(kind, []):
			return "unknown key '%s' for %s" % [key, kind]
	match kind:
		"ticks": return "" if is_count(step.ticks, 1, MAX_TICKS) else "ticks must be 1..%d" % MAX_TICKS
		"until":
			if not is_count(step.get("max_ticks"), 1, MAX_TICKS): return "until needs max_ticks 1..%d" % MAX_TICKS
			return validate_conditions(step.until)
		"assert": return validate_conditions(step.assert)
		"poke":
			if not (step.poke in ["body_center", "miss"] or (typeof(step.poke) == TYPE_ARRAY and step.poke.size() == 2 and step.poke.all(func(v): return typeof(v) == TYPE_FLOAT))):
				return "poke must be body_center, miss or [x, y]"
			if step.has("offset") and not (typeof(step.offset) == TYPE_ARRAY and step.offset.size() == 2 and step.offset.all(func(v): return typeof(v) == TYPE_FLOAT)): return "offset must be [dx, dy]"
			if step.get("input", "touch") not in ["touch", "mouse"]: return "input must be touch or mouse"
		"arm_idle":
			if not Blob.SpecialIdle.has(str(step.arm_idle)) or step.arm_idle == "NONE": return "unknown idle '%s'" % step.arm_idle
			if typeof(step.get("at")) != TYPE_FLOAT or step.at < 0 or step.at > 600: return "arm_idle needs at (seconds, 0..600)"
		"capture": return "" if typeof(step.capture) == TYPE_STRING and step.capture.is_valid_identifier() else "capture name must be an identifier"
		"viewport": return "" if typeof(step.viewport) == TYPE_ARRAY and step.viewport.size() == 2 and is_count(step.viewport[0], 160, 4096) and is_count(step.viewport[1], 160, 4096) else "viewport must be [width, height]"
		"label": return "" if typeof(step.label) == TYPE_STRING else "label must be text"
		"equip": return "" if typeof(step.equip) == TYPE_STRING and step.get("slot") in Blob.Attachments.AssetCatalog.slots() else "equip needs an asset_id and a slot (head, face, neck, back)"
		"unequip": return "" if step.unequip in Blob.Attachments.AssetCatalog.slots() else "unequip needs a slot"
		"save_probe": return "" if typeof(step.save_probe) == TYPE_DICTIONARY and step.save_probe.values().all(func(v): return typeof(v) == TYPE_STRING) else "save_probe must be an object of text values"
		"save_wait": return "" if is_count(step.save_wait, 1, 9) else "save_wait must be 1..9 seconds"
		"save_fixture":
			if typeof(step.save_fixture) != TYPE_STRING or not step.save_fixture.is_valid_identifier(): return "save_fixture name must be an identifier"
			if not SAVE_FILES.any(func(file): return FileAccess.file_exists(SAVE_DIR + step.save_fixture + "/" + file)):
				return "save fixture '%s' has none of %s in %s" % [step.save_fixture, ", ".join(SAVE_FILES), SAVE_DIR + step.save_fixture]
		"restart": return "" if step.restart in RESTART_MODES else "restart must be one of %s" % ", ".join(RESTART_MODES)
		"settings": return "" if step.settings in SETTINGS_TAPS else "unknown Settings action"
		"room_tap": return "" if step.room_tap is String else "room_tap needs an item id or empty string"
		"wardrobe_tap":
			var target = step.wardrobe_tap
			return "" if target is Array and target.size() == 2 and target[0] in Blob.Attachments.AssetCatalog.slots() and target[1] is String else "wardrobe_tap needs [slot, item id or empty string]"
		"own", "wear", "take_off":
			if step.has("expect") and not Inventory.Result.has(str(step.expect)): return "expect must be one of " + ", ".join(Inventory.Result.keys())
			if kind == "take_off": return "" if step.take_off in Blob.Attachments.AssetCatalog.slots() else "take_off needs a slot"
			return "" if typeof(step[kind]) == TYPE_STRING and step[kind] != "" else "%s needs an item id" % kind
	return ""

func validate_conditions(conditions) -> String:
	if typeof(conditions) != TYPE_ARRAY or conditions.is_empty(): return "conditions must be a list of [field, op, value]"
	for condition in conditions:
		if typeof(condition) != TYPE_ARRAY or condition.size() != 3: return "each condition is [field, op, value]"
		if condition[0] not in FIELDS: return "unknown field '%s'" % condition[0]
		if condition[1] not in OPS: return "unknown operator '%s'" % condition[1]
	return ""

func play(fixture: Dictionary, attempt: int) -> bool:
	trace.clear()
	events.clear()
	tick = 0
	var size: Array = fixture.get("viewport", [720, 1280])
	view = SubViewport.new()
	view.size = Vector2i(int(size[0]), int(size[1]))
	view.handle_input_locally = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	actor = Game.instantiate()
	var free_jump: bool = actor.free_jump_enabled
	actor.set_script(ManualBlob)
	actor.free_jump_enabled = free_jump
	var authored: bool = fixture.get("renderer", "authored") == "authored"
	actor.use_adobe_idle = authored
	actor.use_adobe_reactions = authored
	view.add_child(actor)
	actor.audio_manager.muted = false # Dummy driver: silent, but requested events are observable.
	actor.audio_manager.event_played.connect(func(id: String) -> void: events.append(id))
	actor.rng.seed = int(fixture.seeds.rng)
	actor.idle_rng.seed = int(fixture.seeds.idle_rng)
	events.clear() # Drop the launch cue emitted in _ready before unmuting is observable.
	# Restart fixtures: like a feature at startup, register the probe section on every launch.
	if segment >= 0:
		store.register(PROBE, 1, {}, func(data): return data is Dictionary)
	print("SCENARIO_START %s version=%d run=%d%s seeds=%d/%d viewport=%dx%d renderer=%s mode=%s godot=%s commit=%s profile=isolated" % [
		fixture.id, int(fixture.version), attempt + 1, "" if segment < 0 else " segment=%d" % (segment + 1), int(fixture.seeds.rng), int(fixture.seeds.idle_rng),
		view.size.x, view.size.y, fixture.get("renderer", "authored"), "render" if render else "headless", Engine.get_version_info().string, commit])
	record("start")
	var ok := true
	var steps: Array = fixture.steps
	# Step numbers stay those of the whole fixture; a segment plays from after the previous restart.
	var first := 0
	var restarts := 0
	if segment > 0:
		for index in steps.size():
			if steps[index].has("restart"):
				restarts += 1
				if restarts == segment:
					first = index + 1
					break
	for index in range(first, steps.size()):
		var reason: String = await do_step(fixture, steps[index])
		if reason != "":
			print("SCENARIO_FAILED %s step=%d %s" % [fixture.id, index + 1, reason])
			fail("%s step %d: %s" % [fixture.id, index + 1, reason])
			ok = false
			break
		if steps[index].has("restart"):
			restart_mode = steps[index].restart
			print("SCENARIO_RESTART %s segment=%d step=%d mode=%s" % [fixture.id, segment + 1, index + 1, restart_mode])
			break
	if ok and restart_mode == "":
		print("SCENARIO_PASS %s run=%d ticks=%d" % [fixture.id, attempt + 1, tick])
	view.free()
	return ok

func do_step(fixture: Dictionary, step: Dictionary) -> String:
	if step.has("label"):
		print("STEP label: " + step.label)
		return ""
	if step.has("ticks"):
		advance_ticks(int(step.ticks))
		record("ticks %d" % int(step.ticks))
	elif step.has("until"):
		for i in range(int(step.max_ticks)):
			if conditions_hold(step.until) == "":
				break
			advance_ticks(1)
		var reason := conditions_hold(step.until)
		if reason != "":
			return "until not reached within %d ticks: %s" % [int(step.max_ticks), reason]
		record("until")
	elif step.has("poke"):
		var point := poke_point(step)
		for down in [true, false]:
			if step.get("input", "touch") == "mouse":
				var mouse := InputEventMouseButton.new()
				mouse.button_index = MOUSE_BUTTON_LEFT
				mouse.position = point
				mouse.pressed = down
				view.push_input(mouse, true)
			else:
				var touch := InputEventScreenTouch.new()
				touch.position = point
				touch.pressed = down
				view.push_input(touch, true)
		record("poke %s at (%.1f, %.1f)" % [str(step.poke), point.x, point.y])
	elif step.has("arm_idle"):
		IdleFixture.arm(actor, Blob.SpecialIdle[str(step.arm_idle)], float(step.at))
		record("arm_idle %s at %.2f (forced setup)" % [step.arm_idle, step.at])
	elif step.has("assert"):
		var reason := conditions_hold(step.assert)
		record("assert")
		events.clear()
		if reason != "":
			return "assert failed: " + reason
	elif step.has("equip"):
		if not actor.equip_attachment(step.slot, step.equip):
			return "could not equip %s on %s" % [step.equip, step.slot]
		record("equip %s on %s (fixture setup)" % [step.equip, step.slot])
	elif step.has("unequip"):
		actor.unequip_attachment(step.unequip)
		record("unequip %s" % step.unequip)
	elif step.has("save_probe"):
		if store.set_section(PROBE, step.save_probe) != store.can_write(PROBE):
			return "the probe write disagrees with profile writability"
		record("save_probe %s" % JSON.stringify(step.save_probe))
	elif step.has("save_wait"):
		# Real time: the store writes about 0.9 s after a change, from its own _process. Game time does not move.
		var deadline := Time.get_ticks_msec() + int(step.save_wait) * 1000
		while store._dirty and Time.get_ticks_msec() < deadline:
			await process_frame
		if store._dirty:
			return "the save store did not write within %d s" % int(step.save_wait)
		record("save_wait written")
	elif step.has("save_fixture"):
		# The files the next launch finds. This process must not write over them as it ends.
		store._dirty = false
		store.saving_enabled = false
		clear_save_files()
		for file in SAVE_FILES:
			var source: String = SAVE_DIR + step.save_fixture + "/" + file
			if FileAccess.file_exists(source):
				var target := FileAccess.open("user://" + file, FileAccess.WRITE)
				if target == null:
					return "could not install %s" % file
				target.store_buffer(FileAccess.get_file_as_bytes(source))
				target.close()
		record("save_fixture %s (synthetic files)" % step.save_fixture)
	elif step.has("restart"):
		record("restart %s" % step.restart)
	elif step.has("settings") or step.has("wardrobe_tap") or step.has("room_tap"):
		var error := await tap_settings(step)
		if error != "":
			return error
		record(JSON.stringify(step))
	elif step.has("own") or step.has("wear") or step.has("take_off"):
		var result: int
		var action: String
		if step.has("own"):
			result = customization.grant(step.own)
			action = "own " + step.own
		elif step.has("wear"):
			result = customization.equip(step.wear)
			action = "wear " + step.wear
		else:
			result = customization.unequip(step.take_off)
			action = "take_off " + step.take_off
		var expected: String = step.get("expect", "OK")
		var got: String = Inventory.Result.keys()[result]
		if got != expected:
			return "%s: expected %s, got %s" % [action, expected, got]
		record(action if got == "OK" else "%s -> %s" % [action, got])
	elif step.has("viewport"):
		view.size = Vector2i(int(step.viewport[0]), int(step.viewport[1]))
		actor._resize() # The manual actor does not run _process, which normally calls this.
		record("viewport %dx%d" % [view.size.x, view.size.y])
	elif step.has("capture"):
		if not render:
			print("CAPTURE_SKIPPED %s (headless)" % step.capture)
			return ""
		actor.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var file := "%s/%s-%s.png" % [out_dir, fixture.id, step.capture]
		if out_dir == "" or image == null or image.save_png(file) != OK:
			return "capture %s could not be saved" % step.capture
		print("CAPTURE %s %s %dx%d" % [step.capture, file, image.get_width(), image.get_height()])
	return ""

## Inputs for a tick are pushed before its advance; one tick is exactly 1/60 s of game time.
func settings_button():
	return actor.get_node("SoundHUD/VolumeButton")

func wardrobe_menu():
	return settings_button().panel.get_node("WardrobeMenu")

func wardrobe_entry() -> Button:
	return settings_entry("Wardrobe")

func settings_entry(title: String) -> Button:
	for child in actor.get_node("SoundHUD/CustomizationBar").get_children():
		if child is Button and child.text == title:
			return child
	return null

func room():
	return actor.get_node("RoomFurniture")

func tap_settings(step: Dictionary) -> String:
	await process_frame
	await process_frame
	var button: Button
	if step.has("wardrobe_tap"):
		var target: Array = step.wardrobe_tap
		button = wardrobe_menu().tiles.get("%s/%s" % target)
	elif step.has("room_tap"):
		button = room().tiles.get(step.room_tap)
	else:
		match step.settings:
			"open", "close": button = settings_button()
			"wardrobe": button = wardrobe_entry()
			"room": button = settings_entry("Furniture")
			"back":
				var open_menu = room().menu if room().menu.visible else wardrobe_menu()
				for child in open_menu.get_children():
					if child is Button and child.text == "Back":
						button = child
	if button == null or not button.is_visible_in_tree():
		return "settings action has no visible target: %s" % JSON.stringify(step)
	var point := button.get_global_transform_with_canvas() * (button.size / 2)
	if not Rect2(Vector2.ZERO, Vector2(view.size)).has_point(point):
		return "settings target lies outside the viewport: %s" % button.text
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = down
		view.push_input(touch, true)
	await process_frame
	if step.get("settings") in ["wardrobe", "room"]:
		await process_frame
		if settings_button().panel.get_global_rect().end.y > button.get_global_rect().position.y:
			return "customization panel did not open above its HUD control"
	return ""

func advance_ticks(count: int) -> void:
	for i in range(count):
		var stage: int = actor.idle_stage
		var idle: int = actor.active_idle
		actor.advance(TICK)
		tick += 1
		if actor.idle_stage != stage or actor.active_idle != idle:
			record("change")

func poke_point(step: Dictionary) -> Vector2:
	var point: Vector2
	if step.poke is Array:
		point = Vector2(step.poke[0], step.poke[1])
	elif step.poke == "miss":
		point = Vector2(24, actor.last_size.y - 24)
	else:
		point = actor.body_position + (Vector2(0, -75) * actor._fallback_body_scale()).rotated(actor.body_angle)
	if step.has("offset"):
		point += Vector2(step.offset[0], step.offset[1])
	return point

func value_of(field: String):
	match field:
		"tick": return tick
		"idle_time": return snappedf(actor.idle_time, 0.0001)
		"stage": return Blob.IdleStage.keys()[actor.idle_stage]
		"special_idle": return Blob.SpecialIdle.keys()[actor.active_idle]
		"asleep": return actor.asleep
		"annoyance": return snappedf(actor.annoyance, 0.0001)
		"tier": return actor.tier()
		"streak": return actor.successful_poke_streak
		"reaction": return Blob.Reaction.keys()[actor.reaction]
		"reaction_active": return actor.reaction != Blob.Reaction.NONE
		"elapsed": return snappedf(actor.elapsed, 0.0001)
		"body_x": return snappedf(actor.body_position.x, 0.01)
		"body_y": return snappedf(actor.body_position.y, 0.01)
		"scale_x": return snappedf(actor.body_scale.x, 0.0001)
		"scale_y": return snappedf(actor.body_scale.y, 0.0001)
		"angle": return snappedf(actor.body_angle, 0.0001)
		"jump_returning": return actor.jump_returning
		"events": return events.duplicate()
		"attachments": return [] if actor.attachments == null else actor.attachments.equipped.keys()
		"save_probe": return store.get_section(PROBE)
		"save_notice": return store.notice
		"save_files": return save_files()
		"saving_enabled": return store.saving_enabled
		"owned": return as_json(customization.data.owned)
		"equipped": return as_json(customization.data.equipped)
		"menu":
			if not settings_button().panel.visible: return "closed"
			return "wardrobe" if wardrobe_menu().visible else "settings"
		"wardrobe_entry":
			var entry := wardrobe_entry()
			return entry != null and entry.is_visible_in_tree()
		"wardrobe_rows":
			var rows := {}
			for key in wardrobe_menu().tiles:
				rows[key] = wardrobe_menu().tiles[key].button_pressed
			return rows
		"wardrobe_locked": return wardrobe_menu().message.text
		"intro_visible": return actor._show_intro()
		"placed": return as_json(customization.data.placed)
		"room_order": return room().sprite.z_index
		"room_fits":
			var sprite: Sprite2D = room().sprite
			if sprite.texture == null or not sprite.visible: return false
			var bounds := sprite.get_global_transform_with_canvas() * sprite.get_rect()
			var viewport := Rect2(Vector2.ZERO, Vector2(view.size))
			var ground_fraction := sprite.position.y / viewport.size.y
			var in_zone := ground_fraction < 0.47 if sprite.z_index < 0 else ground_fraction > 0.64
			return in_zone and viewport.encloses(bounds) and (not room().menu.is_visible_in_tree() or viewport.encloses(room().menu.get_global_rect()))
	return null

## Saved data as fixture JSON would hold it (whole numbers are floats there), for == comparisons.
func as_json(value):
	return JSON.parse_string(JSON.stringify(value))

## JSON numbers are floats; recorded values are rounded to 4 decimals, so numbers match within that.
func same(a, b) -> bool:
	if typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]:
		return absf(float(a) - float(b)) < 0.00005
	return typeof(a) == typeof(b) and a == b

func conditions_hold(conditions: Array) -> String:
	for condition in conditions:
		var actual = value_of(condition[0])
		var expected = condition[2]
		var ok := false
		match condition[1]:
			"==": ok = same(actual, expected)
			"!=": ok = not same(actual, expected)
			"<": ok = actual < expected
			"<=": ok = actual <= expected
			">": ok = actual > expected
			">=": ok = actual >= expected
			"in": ok = typeof(expected) == TYPE_ARRAY and expected.any(func(item): return same(actual, item))
			"has": ok = typeof(actual) == TYPE_ARRAY and actual.any(func(item): return same(item, expected))
			"lacks": ok = typeof(actual) == TYPE_ARRAY and not actual.any(func(item): return same(item, expected))
		if not ok:
			return "%s %s %s (actual %s)" % [condition[0], condition[1], str(expected), str(actual)]
	return ""

func record(action: String) -> void:
	var line := "STEP %s | tick=%d idle_time=%.4f stage=%s idle=%s asleep=%s annoyance=%.4f tier=%d streak=%d reaction=%s elapsed=%.4f body=(%.2f, %.2f) scale=(%.4f, %.4f) events=%s" % [
		action, tick, actor.idle_time, value_of("stage"), value_of("special_idle"), actor.asleep, actor.annoyance, actor.tier(),
		actor.successful_poke_streak, value_of("reaction"), actor.elapsed, actor.body_position.x, actor.body_position.y,
		actor.body_scale.x, actor.body_scale.y, ",".join(events)]
	trace.append(line)
	print(line)
