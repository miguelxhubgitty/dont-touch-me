extends SceneTree
## Test-only. tests/run.ps1 runs this before any other Godot check: it fails unless Godot's
## user:// directory resolves inside the per-run temp profile (DTM_TEST_PROFILE), so no suite can
## read or write a player's real settings or saves. On macOS, user:// follows HOME
## (~/Library/Application Support), which run.ps1 also points at the temp profile.

func _initialize() -> void:
	for child in root.get_children():
		child.free()
	var profile := OS.get_environment("DTM_TEST_PROFILE").replace("\\", "/").trim_suffix("/")
	var user_dir := OS.get_user_data_dir().replace("\\", "/")
	if profile == "" or not user_dir.to_lower().begins_with(profile.to_lower() + "/"):
		printerr("FAIL: user:// is %s, outside the test profile %s; refusing to run tests" % [user_dir, profile])
		quit(1)
		return
	print("Profile isolated: user:// is inside the per-run test profile")
	quit(0)
