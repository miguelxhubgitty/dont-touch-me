extends SceneTree
## Run with a real renderer: godot --path . --script release/tools/generate_assets.gd
## Use actual 3D gameplay for screenshots and the original character for the feature graphic.
const Capture = preload("res://release/tools/duel_capture.gd")
const Blob = preload("res://scripts/blob.gd")
const Fingerprint = preload("res://release/tools/source_fingerprint.gd")
const Typography = preload("res://scripts/typography.gd")
var output := "res://release/assets/"
const PAPER := Color("f6f2e9")
var records: Array[Dictionary] = []
var failed := false

class FeatureGraphic extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1024, 500), Color("f6f2e9"))
		Typography.draw_text(self, "Don't Touch Me", Vector2(72, 219), 65, Color("202124"), true)
		Typography.draw_text(self, "One poke starts a duel.", Vector2(75, 269), 24, Color("7f786c"))
		Typography.draw_text(self, "Block his attacks. First to ten wins.", Vector2(75, 412), 19, Color("7f786c"))

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--finalize-release"):
		printerr("Store captures are release-only. See BRANCH_WORKFLOW.md; pass -- --finalize-release after gameplay/text freeze.")
		quit(1)
		return
	call_deferred("run")

func save_image(image: Image, relative: String, kind: String, opaque := true) -> void:
	var path := output + relative
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	image.convert(Image.FORMAT_RGB8 if opaque else Image.FORMAT_RGBA8)
	var error := image.save_png(path)
	if error != OK:
		failed = true
		printerr("Image save failed: ", path, " ", error)
	records.append({"file": relative, "width": image.get_width(), "height": image.get_height(), "kind": kind, "opaque": opaque})

func svg_image(path: String, pixels: int, square_background := false) -> Image:
	var svg := FileAccess.get_file_as_string(path)
	if square_background:
		svg = svg.replace(' rx="112"', '')
	var image := Image.new()
	var error := image.load_svg_from_string(svg, float(pixels) / 512.0)
	if error != OK:
		failed = true
		printerr("SVG rasterization failed: ", path)
	return image

func write_text(path: String, content: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		failed = true
		return
	file.store_string(content)

func run() -> void:
	var stage := OS.get_environment("DTM_RENDER_ROOT")
	if not stage.is_empty():
		output = stage.replace("\\", "/").path_join("assets") + "/"
	root.size = Vector2i(432, 768)
	save_image(svg_image("res://icon.svg", 1024, true), "icons/master-1024.png", "master_icon")
	save_image(svg_image("res://icon.svg", 512, true), "icons/google-play-512.png", "play_icon", false)
	save_image(svg_image("res://icon.svg", 1024, true), "icons/ios/AppIcon.appiconset/AppIcon-1024.png", "ios_icon")
	write_text(output + "icons/ios/AppIcon.appiconset/Contents.json", JSON.stringify({"images": [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}}, "\t"))
	var densities := {"mdpi": [48, 108], "hdpi": [72, 162], "xhdpi": [96, 216], "xxhdpi": [144, 324], "xxxhdpi": [192, 432]}
	for density in densities:
		save_image(svg_image("res://icon.svg", densities[density][0], true), "android/res/mipmap-%s/ic_launcher.png" % density, "android_launcher", false)
		save_image(svg_image("res://assets/icon_foreground.svg", densities[density][1]), "android/res/mipmap-%s/ic_launcher_foreground.png" % density, "android_adaptive_foreground", false)
		save_image(svg_image("res://assets/icon_monochrome.svg", densities[density][1]), "android/res/mipmap-%s/ic_launcher_monochrome.png" % density, "android_monochrome", false)
	write_text(output + "android/res/mipmap-anydpi-v26/ic_launcher.xml", '<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@color/icon_background"/><foreground android:drawable="@mipmap/ic_launcher_foreground"/></adaptive-icon>\n')
	write_text(output + "android/res/mipmap-anydpi-v33/ic_launcher.xml", '<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@color/icon_background"/><foreground android:drawable="@mipmap/ic_launcher_foreground"/><monochrome android:drawable="@mipmap/ic_launcher_monochrome"/></adaptive-icon>\n')
	write_text(output + "android/res/values/colors.xml", '<?xml version="1.0" encoding="utf-8"?>\n<resources><color name="icon_background">#f6f2e9</color></resources>\n')
	await feature_graphic()
	var targets := {
		"google-play": Vector2i(1080, 1920),
		"iphone-medium-reference": Vector2i(1179, 2556),
		"iphone-large-reference": Vector2i(1320, 2868),
		"ipad-reference": Vector2i(2064, 2752),
	}
	for target in targets:
		for situation in ["01-sword", "02-jab", "03-balloon", "04-parry", "05-one-poke"]:
			await capture(target, targets[target], situation)
	var typography_sources := {}
	for source in ["scripts/typography.gd", "assets/typography/phrases.gd", "assets/fonts/SpaceGrotesk.ttf", "assets/fonts/title.tres"]:
		typography_sources[source] = Fingerprint.digest("res://" + source)
	for phrase in Typography.Phrases.PHRASES.values():
		var source: String = phrase.texture.resource_path.trim_prefix("res://")
		typography_sources[source] = Fingerprint.digest("res://" + source)
	write_text(output + "manifest.json", JSON.stringify({
		"generated_by": "release/tools/generate_assets.gd",
		"engine": Engine.get_version_info().string,
		"source_script_sha256": Fingerprint.digest("res://rivalry/three/duel.gd"),
		"capture_sha256": Fingerprint.digest("res://release/tools/duel_capture.gd"),
		"source_hash_mode": Fingerprint.MODE,
		"typography_sources_sha256": typography_sources,
		"screenshot_provenance": "The production 3D duel and HUD in Godot SubViewports on Windows. Deterministic gameplay moments in an isolated session. No compositing, captions, device frames or resizing. Apple reference renders require comparison with the iOS build.",
		"assets": records,
	}, "\t"))
	print("Release assets generated: %d PNGs; failures: %s" % [records.size(), failed])
	quit(1 if failed else 0)

func feature_graphic() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 500)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var graphic := FeatureGraphic.new()
	viewport.add_child(graphic)
	var blob := Blob.new()
	viewport.add_child(blob)
	blob.set_process(false)
	blob.intro_alpha = 0
	blob.anchor = Vector2(801, 343)
	blob.clock = 0.8
	blob._update_pose()
	blob.gaze = Vector2(-11, 0)
	blob.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	save_image(viewport.get_texture().get_image(), "google-play-feature-1024x500.png", "feature_graphic")
	viewport.queue_free()

func capture(target: String, pixels: Vector2i, situation: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = pixels
	# Reproduce the game's expanding reference canvas in the renderer itself.
	var factor := minf(float(pixels.x) / 720.0, float(pixels.y) / 1280.0)
	viewport.size_2d_override = Vector2i(roundi(pixels.x / factor), roundi(pixels.y / factor))
	viewport.size_2d_override_stretch = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var duel := Capture.new()
	viewport.add_child(duel)
	duel.freeze_at(situation)
	await process_frame
	await RenderingServer.frame_post_draw
	save_image(viewport.get_texture().get_image(), "screenshots/%s/%s.png" % [target, situation], "actual_gameplay_render")
	viewport.queue_free()
