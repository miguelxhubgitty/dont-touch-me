extends SceneTree

const Store := preload("res://scripts/save_store.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var profile := OS.get_environment("DTM_TEST_PROFILE").replace("\\", "/").trim_suffix("/")
	var user_dir := OS.get_user_data_dir().replace("\\", "/")
	if profile.is_empty() or not user_dir.to_lower().begins_with(profile.to_lower() + "/"):
		printerr("Refusing to run outside the lock test profile")
		quit(1)
		return
	var store := root.get_node("SaveStore")
	var mode := OS.get_cmdline_user_args()[0]
	var validate := func(data): return data is Dictionary and data.get("count", -1) >= 0
	if mode == "hold" and store.saving_enabled:
		print("PROFILE_LOCK_READY " + user_dir)
		return
	if mode == "contend":
		var data: Dictionary = store.register("lock_test", 1, {"count": 0}, validate)
		if store.notice == Store.PROFILE_BUSY_NOTICE and data.count == 0 \
				and not store.can_write("lock_test") and not store.set_section("lock_test", {"count": 99}) \
				and not store.flush():
			quit(0)
			return
	if mode == "recover" and store.saving_enabled:
		var migrate := func(version, data):
			return {"count": data.count + 1} if version == 1 else null
		var data: Dictionary = store.register("lock_test", 2, {"count": 0}, validate, migrate)
		if data.count == 10 and store.flush():
			quit(0)
			return
	printerr("Unexpected lock test state: ", mode, " ", store.notice)
	quit(1)
