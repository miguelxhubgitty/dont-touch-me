extends SceneTree

const Game := preload("res://main.tscn")
const ManualBlob := preload("res://tests/manual_blob.gd")
const Customization := preload("res://scripts/customization/customization.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not Customization.playtest_allowed(OS.is_debug_build(), OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir()):
		printerr("FAIL: isolated debug profile required")
		quit(1)
		return
	var ok := true
	for size in [Vector2i(432, 768), Vector2i(1280, 720)]:
		var view := SubViewport.new()
		view.size = size
		root.add_child(view)
		var actor := Game.instantiate()
		actor.set_script(ManualBlob)
		view.add_child(actor)
		await process_frame
		await process_frame
		var meter := actor.get_node_or_null("SoundHUD/DeveloperAnnoyanceMeter") as ProgressBar
		if "--dtm-annoyance-meter" not in OS.get_cmdline_user_args():
			ok = ok and meter == null
		elif meter == null:
			ok = false
		else:
			var bounds := meter.get_global_rect()
			var fits := Rect2(Vector2.ZERO, Vector2(size)).encloses(bounds) and bounds.size.x > bounds.size.y
			var accepted: bool = actor.touch_at(actor.body_position + Vector2(0, -75) * actor._fallback_body_scale())
			var raised: float = actor.annoyance
			await process_frame
			await process_frame
			var tracked_poke := accepted and raised > 0.0 and is_equal_approx(meter.value, raised)
			for frame in range(600):
				actor.advance(1.0 / 60.0)
			await process_frame
			await process_frame
			var tracked_decay: bool = actor.annoyance < raised and is_equal_approx(meter.value, actor.annoyance)
			ok = ok and fits and tracked_poke and tracked_decay and meter.mouse_filter == Control.MOUSE_FILTER_IGNORE
			print("Meter %s: bounds=%s poke=%s decay=%s" % [size, fits, tracked_poke, tracked_decay])
		view.free()
	print("PASS: developer meter" if ok else "FAIL: developer meter")
	quit(0 if ok else 1)
