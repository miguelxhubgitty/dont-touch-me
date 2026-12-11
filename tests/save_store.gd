extends SceneTree
## SaveStore regression (plans/save-system.md). Every case uses its own folder inside the
## per-run temp profile; tests/run.ps1's profile guard keeps this off real player data.

const Store := preload("res://scripts/save_store.gd")
const ROOT := "user://save-tests"
var failures := 0
var checks := 0
var case_number := 0
var stores: Array[Node] = []

func _initialize() -> void:
	var profile := OS.get_environment("DTM_TEST_PROFILE").replace("\\", "/").trim_suffix("/")
	var user_dir := OS.get_user_data_dir().replace("\\", "/")
	if profile == "" or not user_dir.to_lower().begins_with(profile.to_lower() + "/"):
		printerr("FAIL: user:// (%s) is not inside the test profile (%s); refusing to touch player data" % [user_dir, profile])
		for child in root.get_children():
			child.free()
		quit(1)
		return
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func valid_counter(data) -> bool:
	return typeof(data) == TYPE_DICTIONARY and typeof(data.get("count")) in [TYPE_INT, TYPE_FLOAT] and data.count >= 0

func new_case() -> String:
	case_number += 1
	var dir := "%s/case-%d" % [ROOT, case_number]
	DirAccess.make_dir_recursive_absolute(dir)
	return dir + "/save.json"

func store_at(path: String):
	for store in stores:
		if store.save_path == path:
			store.load_save()
			return store
	var store = Store.new()
	stores.append(store)
	store.save_path = path
	store.load_save()
	return store

func envelope(sections: Dictionary, schema := 1) -> String:
	return JSON.stringify({"format": "dtm-save", "schema": schema, "written_at": "", "game_version": "", "sections": sections})

func write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func read_text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

func counter_file(count: int) -> String:
	return envelope({"counter": {"version": 1, "data": {"count": count}}})

func counter(store) -> int:
	return int(store.register("counter", 1, {"count": 0}, valid_counter).count)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	fresh_and_round_trip()
	rolling_previous()
	stale_sessions()
	interrupted_writes()
	temp_never_overrides_newer()
	corruption()
	newer_versions()
	sections_migrate_and_quarantine()
	write_failure()
	settings_untouched()
	autoload_present()
	for store in stores:
		store.free()
	print("Save store checks: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)

func fresh_and_round_trip() -> void:
	var path := new_case()
	var store = store_at(path)
	check(counter(store) == 0 and store.notice == "", "fresh profile returns defaults without a notice")
	check(store.flush() and not FileAccess.file_exists(path), "nothing is written until a section changes")
	check(store.set_section("counter", {"count": 7}) and store.flush(), "a changed section is written")
	check(FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"), "save written, no temporary file left")
	check(counter(store_at(path)) == 7, "restart restores the saved value")
	check(not store.set_section("counter", {"count": -1}), "invalid data is refused")
	check(not store.set_section("missing", {}), "unregistered sections are refused")

func rolling_previous() -> void:
	var path := new_case()
	var store = store_at(path)
	counter(store)
	for value in [1, 2, 3]:
		store.set_section("counter", {"count": value})
		check(store.flush(), "write %d succeeds over existing files" % value)
	check(counter(store_at(path)) == 3, "latest write is current")
	check(JSON.parse_string(read_text(path + ".previous")).sections.counter.data.count == 2, ".previous keeps the write before")

func stale_sessions() -> void:
	for changed: String in ["", ".previous", ".tmp"]:
		var path := new_case()
		var stale = store_at(path)
		counter(stale)
		# Simulate an older build or tool that does not participate in the lock.
		write_text(path + changed, counter_file(9))
		var newer := read_text(path + changed)
		check(stale.set_section("counter", {"count": 3}), "stale session buffers an edit")
		check(not stale.flush() and stale.notice == Store.STALE_NOTICE and not stale.can_write("counter"),
			"save conflict refuses the stale write and disables further edits")
		check(read_text(path + changed) == newer, "newer candidate is preserved byte for byte: " + changed)
		var reopened = store_at(path)
		check(counter(reopened) == 9, "reopening restores the newest available progress")
		check(reopened.set_section("counter", {"count": 10}) and reopened.flush(),
			"reopened session can save normally")

	var path := new_case()
	write_text(path, counter_file(1))
	var last_writer = store_at(path)
	counter(last_writer)
	check(last_writer.set_section("counter", {"count": 2}) and last_writer.flush(),
		"writer updates its own baseline after a successful flush")
	var previous := read_text(path)
	var newer := previous.replace('"count": 2', '"count": 9')
	check(newer != previous and newer.length() == previous.length(), "external edit keeps the same length")
	write_text(path, newer)
	check(last_writer.set_section("counter", {"count": 3}) and not last_writer.flush() and read_text(path) == newer,
		"even a same-length external write invalidates the writer's baseline")

## Builds the file state a crash leaves after each step of _write and loads it.
func interrupted_writes() -> void:
	# Step 1: stopped while writing the temporary file.
	var path := new_case()
	write_text(path, counter_file(4))
	write_text(path + ".tmp", counter_file(5).substr(0, 20))
	var store = store_at(path)
	check(counter(store) == 4 and store.notice == "", "half-written temp file is ignored; current save loads")
	store.set_section("counter", {"count": 6})
	check(store.flush() and counter(store_at(path)) == 6, "next write replaces the abandoned temp file")
	# Steps 2-3: temporary file complete, nothing renamed yet.
	path = new_case()
	write_text(path, counter_file(4))
	write_text(path + ".tmp", counter_file(5))
	store = store_at(path)
	check(counter(store) == 5 and store.notice == "", "a complete temp file is the newest save and loads")
	store.set_section("counter", {"count": 7})
	check(store.flush() and counter(store_at(path)) == 7 and not FileAccess.file_exists(path + ".tmp"), "the next write completes normally")
	# Step 4: save.json already moved to .previous, temp file not yet renamed.
	path = new_case()
	write_text(path + ".previous", counter_file(4))
	write_text(path + ".tmp", counter_file(5))
	store = store_at(path)
	check(counter(store) == 5 and store.notice == "", "stop between renames recovers the finished new save")
	check(FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"), "recovered .tmp is promoted to save.json immediately")
	write_text(path + ".tmp", "{\"format\":")
	check(counter(store_at(path)) == 5, "a subsequent truncated .tmp still loads the promoted save")
	store = store_at(path)
	counter(store)
	store.set_section("counter", {"count": 8})
	check(store.flush() and counter(store_at(path)) == 8, "saving continues normally after that recovery")
	# Step 4 with a damaged temp file: fall back to the previous save.
	path = new_case()
	write_text(path + ".previous", counter_file(4))
	write_text(path + ".tmp", "{\"format\":")
	store = store_at(path)
	check(counter(store) == 4 and store.notice == Store.RESTORED_NOTICE, "damaged temp file falls back to .previous with a notice")
	check(not FileAccess.file_exists(path + ".tmp.unreadable"), "half-written temp files are not kept as unreadable copies")

## A leftover temp file must never displace newer or unsupported data (owner requirement).
func temp_never_overrides_newer() -> void:
	# Temp file from this game beside a save.json written by a newer game.
	var path := new_case()
	var newer := envelope({"counter": {"version": 1, "data": {"count": 9}}}, 2)
	write_text(path, newer)
	write_text(path + ".tmp", counter_file(1))
	var store = store_at(path)
	check(not store.saving_enabled and store.notice == Store.NEWER_NOTICE, "temp file beside a newer save: saving disabled")
	counter(store)
	store.set_section("counter", {"count": 2})
	check(not store.flush() and read_text(path) == newer, "newer save.json never replaced")
	# A newer-game temp file is not loaded and not written over.
	path = new_case()
	write_text(path, counter_file(3))
	write_text(path + ".tmp", newer)
	store = store_at(path)
	check(not store.saving_enabled and read_text(path + ".tmp") == newer, "newer temp file kept, saving disabled")
	# A newer .previous is protected too.
	path = new_case()
	write_text(path, counter_file(3))
	write_text(path + ".previous", newer)
	store = store_at(path)
	check(not store.saving_enabled and read_text(path + ".previous") == newer, "newer .previous kept, saving disabled")
	# Temp file that lacks a section, or has an older section version, than save.json or .previous.
	for base_kind in ["save.json", ".previous"]:
		for label in ["missing section", "older section version"]:
			path = new_case()
			var current := envelope({"counter": {"version": 1, "data": {"count": 3}}, "later": {"version": 4, "data": {"x": 1}}})
			var stale_sections := {"counter": {"version": 1, "data": {"count": 5}}}
			if label == "older section version":
				stale_sections["later"] = {"version": 2, "data": {"x": 0}}
			var stale := envelope(stale_sections)
			write_text(path if base_kind == "save.json" else path + ".previous", current)
			write_text(path + ".tmp", stale)
			store = store_at(path)
			check(counter(store) == 3, "%s (%s): surviving file wins over the temp file" % [base_kind, label])
			if base_kind == ".previous":
				check(store.notice == Store.RESTORED_NOTICE, "%s (%s): restoring .previous shows notice" % [base_kind, label])
			check(read_text(path + ".tmp.unused") == stale and not FileAccess.file_exists(path + ".tmp"), "%s (%s): temp file kept as .tmp.unused" % [base_kind, label])
			store.set_section("counter", {"count": 6})
			check(store.flush(), "%s (%s): saving continues" % [base_kind, label])
			var saved = JSON.parse_string(read_text(path)).sections
			check(saved.later.version == 4.0 and saved.later.data.x == 1.0, "%s (%s): the newer section survives the write" % [base_kind, label])
	# A complete temp file beside a damaged save.json: the damaged file is kept, the temp file is
	# promoted immediately, and the good .previous is not overwritten by the next write.
	path = new_case()
	write_text(path, "damaged")
	write_text(path + ".tmp", counter_file(5))
	write_text(path + ".previous", counter_file(4))
	store = store_at(path)
	check(counter(store) == 5 and read_text(path + ".unreadable") == "damaged", "damaged save.json kept aside even when the temp file loads")
	check(FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"), "recovered .tmp promoted over damaged save.json")
	store.set_section("counter", {"count": 6})
	check(store.flush() and read_text(path + ".unreadable") == "damaged", "the damaged copy survives the next write")
	# A damaged .previous beside a good save.json is kept, not overwritten by the rolling rename.
	path = new_case()
	write_text(path, counter_file(3))
	write_text(path + ".previous", "old damage")
	store = store_at(path)
	check(counter(store) == 3 and read_text(path + ".previous.unreadable") == "old damage", "damaged .previous kept aside")
	store.set_section("counter", {"count": 4})
	check(store.flush() and read_text(path + ".previous.unreadable") == "old damage", "the damaged .previous survives the next write")
	# A write refuses to replace files that became newer after loading.
	path = new_case()
	store = store_at(path)
	counter(store)
	write_text(path, newer)
	store.set_section("counter", {"count": 1})
	check(not store.flush() and read_text(path) == newer and not FileAccess.file_exists(path + ".tmp"), "write refuses to replace a save that became newer")
func corruption() -> void:
	var damaged := {
		"truncated": counter_file(1).substr(0, 30),
		"not json": "hello",
		"wrong format": JSON.stringify({"format": "other", "schema": 1, "sections": {}}),
		"schema text": JSON.stringify({"format": "dtm-save", "schema": "1", "sections": {}}),
		"schema fraction": JSON.stringify({"format": "dtm-save", "schema": 1.5, "sections": {}}),
		"sections list": JSON.stringify({"format": "dtm-save", "schema": 1, "sections": []}),
		"section without data": envelope({"counter": {"version": 1}}),
		"section version fraction": envelope({"counter": {"version": 1.5, "data": {"count": 1}}}),
		"section version zero": envelope({"counter": {"version": 0, "data": {"count": 1}}}),
		"section version negative": envelope({"counter": {"version": -1, "data": {"count": 1}}}),
		"too large": " ".repeat(Store.MAX_BYTES + 1),
	}
	for label in damaged:
		var path := new_case()
		write_text(path, damaged[label])
		var original: String = damaged[label]
		var store = store_at(path)
		check(counter(store) == 0, "%s: starts fresh" % label)
		check(store.notice == Store.SET_ASIDE_NOTICE, "%s: notice shown" % label)
		check(not FileAccess.file_exists(path) and read_text(path + ".unreadable") == original, "%s: kept aside byte for byte" % label)
		check(store.saving_enabled, "%s: saving continues" % label)
	# A damaged save with a good previous one restores the previous.
	var path := new_case()
	write_text(path, "garbage")
	write_text(path + ".previous", counter_file(3))
	var store = store_at(path)
	check(counter(store) == 3 and store.notice == Store.RESTORED_NOTICE, "damaged save restores .previous with a notice")
	# Repeated damage never overwrites an earlier unreadable copy.
	write_text(path, "garbage two")
	store_at(path)
	check(read_text(path + ".unreadable") == "garbage" and read_text(path + ".unreadable-2") == "garbage two", "each unreadable copy is kept")
	# Repeated load_save() on a clean path clears an earlier notice.
	store.save_path = new_case()
	store.load_save()
	check(store.notice == "", "load_save clears any earlier notice")

func newer_versions() -> void:
	# A save from a newer game is never overwritten.
	var path := new_case()
	var newer := envelope({"counter": {"version": 1, "data": {"count": 9}}}, 2)
	write_text(path, newer)
	write_text(path + ".previous", counter_file(1))
	var store = store_at(path)
	check(store.notice == Store.NEWER_NOTICE and not store.saving_enabled, "newer schema disables saving with a notice")
	counter(store)
	store.set_section("counter", {"count": 5})
	check(not store.flush(), "flush refuses while saving is disabled")
	check(read_text(path) == newer and JSON.parse_string(read_text(path + ".previous")).sections.counter.data.count == 1, "newer save and .previous untouched")
	# A section from a newer version is kept exactly and cannot be replaced.
	path = new_case()
	var future := {"version": 3, "data": {"count": 9, "new_field": ["x"]}}
	write_text(path, envelope({"counter": future, "other": {"version": 1, "data": {"count": 1}}}))
	store = store_at(path)
	check(counter(store) == 0, "newer section gives the feature its defaults")
	check(not store.set_section("counter", {"count": 1}), "newer section cannot be overwritten")
	store.register("other", 1, {"count": 0}, valid_counter)
	store.set_section("other", {"count": 2})
	check(store.flush(), "other sections still save")
	var saved = JSON.parse_string(read_text(path)).sections
	check(saved.counter == JSON.parse_string(JSON.stringify(future)) and saved.other.data.count == 2, "newer section written back untouched")
	# Unknown sections survive.
	path = new_case()
	write_text(path, envelope({"later_feature": {"version": 1, "data": {"a": [1, 2]}}}))
	store = store_at(path)
	counter(store)
	store.set_section("counter", {"count": 1})
	store.flush()
	check(JSON.parse_string(read_text(path)).sections.later_feature.data.a == [1.0, 2.0], "unknown section preserved")

func sections_migrate_and_quarantine() -> void:
	var path := new_case()
	write_text(path, envelope({"counter": {"version": 1, "data": {"total": 4}}}))
	var store = store_at(path)
	var migrate := func(from: int, data):
		return {"count": data.total} if from == 1 and data.has("total") else null
	var data = store.register("counter", 2, {"count": 0}, valid_counter, migrate)
	check(data.count == 4, "section migrates from version 1 to 2")
	check(store.flush(), "migration is written")
	var saved = JSON.parse_string(read_text(path)).sections.counter
	check(saved.version == 2 and saved.data.count == 4, "saved as version 2")
	var backup := path + ".pre-counter-v1"
	check(JSON.parse_string(read_text(backup)).sections.counter.data.total == 4, "original version 1 kept as .pre-counter-v1")
	for value in [5, 6]:
		store.set_section("counter", {"count": value})
		store.flush()
	check(JSON.parse_string(read_text(backup)).sections.counter.data.total == 4, "the pre-migration copy survives later writes")
	# Migrating a section recovered from .previous still creates the pre-migration backup.
	path = new_case()
	write_text(path, "damaged")
	write_text(path + ".previous", envelope({"counter": {"version": 1, "data": {"total": 9}}}))
	store = store_at(path)
	check(store.register("counter", 2, {"count": 0}, valid_counter, migrate).count == 9, "section recovered from .previous migrates")
	check(store.flush(), "migrated .previous save writes cleanly")
	check(JSON.parse_string(read_text(path + ".pre-counter-v1")).sections.counter.data.total == 9, "pre-migration backup keeps .previous original")
	# Data that fails validation is kept aside and the feature starts fresh.
	path = new_case()
	var bad := {"version": 1, "data": {"count": "lots"}}
	write_text(path, envelope({"counter": bad}))
	store = store_at(path)
	check(counter(store) == 0, "invalid section gives defaults")
	check(store.set_section("counter", {"count": 1}) and store.flush(), "feature can save again")
	saved = JSON.parse_string(read_text(path)).sections
	check(saved.counter.data.count == 1 and saved["counter.unreadable"] == JSON.parse_string(JSON.stringify(bad)), "invalid section kept as counter.unreadable")

func write_failure() -> void:
	var path := new_case()
	var store = store_at(path)
	counter(store)
	DirAccess.make_dir_absolute(path + ".tmp")
	store.set_section("counter", {"count": 1})
	check(not store.flush(), "write fails if the temporary file is blocked")
	check(store.notice == Store.WRITE_FAILED_NOTICE and not store.saving_enabled, "failure is reported and saving stops")

func settings_untouched() -> void:
	var files := {"user://audio_settings.cfg": "[audio]\nmuted=false\n", "user://audio_volumes.cfg": "[volumes]\nMusic=36\n\n[display]\norientation=\"Portrait\"\n"}
	# These are the shared test profile's real settings files. Put back what was
	# there, so later suites keep the default (muted) sound.
	var previous := {}
	for file in files:
		previous[file] = read_text(file) if FileAccess.file_exists(file) else null
		write_text(file, files[file])
	var store = store_at(new_case())
	counter(store)
	store.set_section("counter", {"count": 2})
	store.flush()
	for file in files:
		check(read_text(file) == files[file], "%s unchanged by the save store" % file.get_file())
	for file in previous:
		if previous[file] == null:
			DirAccess.remove_absolute(file)
		else:
			write_text(file, previous[file])

func autoload_present() -> void:
	var autoload := root.get_node_or_null("SaveStore")
	check(autoload != null and autoload.get_script() == Store, "SaveStore autoload is registered")
	check(autoload != null and autoload.save_path == "user://save.json" and not FileAccess.file_exists("user://save.json"), "the current game creates no save file")
