extends Node
## Local save (plans/save-system.md). Autoload "SaveStore". Owns one JSON file,
## user://save.json, made of independently versioned sections that features register.
## It knows nothing about gameplay. Audio and orientation settings stay in their own files.
##
## Feature use:
##   var data = SaveStore.register("discoveries", 1, {"seen": []}, validate, migrate)
##   SaveStore.set_section("discoveries", data)   # written shortly after, and on quit/background
##
## Never deletes or overwrites data it cannot read or does not understand:
## - an unreadable file is renamed to *.unreadable[-n] and kept;
## - a save from a newer game (schema above SCHEMA) disables saving for the session;
## - sections from newer versions and unknown sections are written back exactly as read;
## - a section that fails validation or migration is kept, untouched, as <name>.unreadable
##   and the feature starts from its defaults.

signal notice_changed(text: String)

const FORMAT := "dtm-save"
const SCHEMA := 1
const MAX_BYTES := 1048576
const WRITE_DELAY := 0.9
const NOTICE_SECONDS := 5.4
const RESTORED_NOTICE := "Restored your previous save."
const SET_ASIDE_NOTICE := "Your save could not be read. It was kept aside."
const BLOCKED_NOTICE := "Your save could not be read or moved. Progress will not be saved this session."
const NEWER_NOTICE := "This save is from a newer version of the game. Progress will not be saved here."
const STALE_NOTICE := "The save changed outside this session. Reopen the game to continue saving."
const WRITE_FAILED_NOTICE := "Progress could not be saved."
const PROFILE_BUSY_NOTICE := "This save is open in another game window. Close it and reopen this window to save."
const PROFILE_LOCK_NOTICE := "The save could not be locked. Progress will not be saved this session."
const PROFILE_LOCK_CLASS := &"DTMProfileLock"
const PROFILE_LOCK_BUSY := -2
const PROFILE_LOCK_EXTENSION := "res://native/save_lock/profile_lock.gdextension"

var save_path := "user://save.json"
var notice := ""
var saving_enabled := false
var newer_save := false # The save file was written by a newer game (nothing read or written).
## Raw sections as read from disk: name -> {"version": int, "data": Variant}. Kept verbatim
## for anything not registered, newer than supported, or invalid.
var _raw: Dictionary = {}
## Registered sections: name -> {"version", "default", "validate", "migrate", "data", "locked"}.
var _sections: Dictionary = {}
var _loaded_schema := 0
var _loaded_from := ""
## Sections upgraded since loading: name -> stored version. The first write keeps a copy first.
var _migrated: Dictionary = {}
var _dirty := false
var _write_timer := -1.0
var _notice_timer := 0.0
var _label: Label
var _disk_snapshot := PackedStringArray()
var _lock_handle := -1
var _locked_path := ""
var duel_only := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A normal duel shares ownership of the installed profile, never companion recovery.
	var args := OS.get_cmdline_args()
	duel_only = self == get_node_or_null("/root/SaveStore") and not ("--script" in args or "-s" in args or "res://main.tscn" in args or "main.tscn" in args) and not Engine.is_editor_hint()
	if duel_only:
		saving_enabled = _acquire_profile()
		return
	load_save()

## Reads the save into memory. Called once at startup; tests call it again after changing save_path.
func load_save() -> void:
	_raw.clear()
	_sections.clear()
	_dirty = false
	_write_timer = -1.0
	_loaded_schema = 0
	_loaded_from = ""
	_migrated.clear()
	notice = ""
	_notice_timer = 0.0
	newer_save = false
	saving_enabled = _acquire_profile()
	if not saving_enabled:
		return
	_load_candidates()
	_disk_snapshot = _save_snapshot()

static func uses_native_profile_lock() -> bool:
	if OS.has_feature("macos"):
		if OS.has_feature("editor"):
			return FileAccess.file_exists("res://native/save_lock/profile_lock.dylib")
		return OS.has_feature("dtm_alpha") and ClassDB.class_exists(PROFILE_LOCK_CLASS)
	return OS.has_feature("x86_64") and (OS.has_feature("windows") or OS.has_feature("linux")) \
		and (OS.has_feature("editor") or ClassDB.class_exists(PROFILE_LOCK_CLASS))

static func web_profile_locked() -> bool:
	return OS.has_feature("web") and OS.has_feature("dtm_alpha") \
			and JavaScriptBridge.eval("window.dtmProfileLocked === true ? 1 : 0", true) == 1

func _acquire_profile() -> bool:
	if OS.has_feature("web") and OS.has_feature("dtm_alpha"):
		return web_profile_locked()
	if not uses_native_profile_lock():
		# Never read or recover an exported Mac Alpha profile without its adapter.
		if OS.has_feature("macos") and OS.has_feature("dtm_alpha") and not OS.has_feature("editor"):
			_show(PROFILE_LOCK_NOTICE)
			return false
		return true
	var path := ProjectSettings.globalize_path(save_path) + ".lock"
	if _lock_handle >= 0 and _locked_path == path:
		return true
	_release_profile()
	if not ClassDB.class_exists(PROFILE_LOCK_CLASS):
		GDExtensionManager.load_extension(PROFILE_LOCK_EXTENSION)
	if ClassDB.class_exists(PROFILE_LOCK_CLASS):
		_lock_handle = ClassDB.class_call_static(PROFILE_LOCK_CLASS, &"acquire", path)
	if _lock_handle >= 0:
		_locked_path = path
		return true
	_show(PROFILE_BUSY_NOTICE if _lock_handle == PROFILE_LOCK_BUSY else PROFILE_LOCK_NOTICE)
	return false

func _release_profile() -> void:
	if _lock_handle >= 0:
		ClassDB.class_call_static(PROFILE_LOCK_CLASS, &"release", _lock_handle)
	_lock_handle = -1
	_locked_path = ""

## Flush before freeing ownership. Reopen by loading a fresh snapshot.
func close_profile() -> void:
	flush()
	saving_enabled = false
	_release_profile()

func _load_candidates() -> void:
	var set_aside := false
	# A temporary file only survives a write that did not finish, so when it is complete it is
	# normally the newest save. A half-written one is ignored (the next write replaces it).
	var candidates := [save_path + ".tmp", save_path, save_path + ".previous"]
	var parsed := {}
	for path in candidates:
		if FileAccess.file_exists(path):
			parsed[path] = parse_file(path)
			# Anything written by a newer game anywhere: read nothing and never write over it.
			if parsed[path] is int and parsed[path] == SCHEMA + 1:
				saving_enabled = false
				newer_save = true
				_show(NEWER_NOTICE)
				return
	# The temporary file must not hide data that save.json or .previous has (a section it lacks,
	# or a newer version of one); then the surviving file is the safer choice.
	if parsed.get(candidates[0]) is Dictionary:
		for other in candidates.slice(1):
			if parsed.get(other) is Dictionary and not _covers(parsed[candidates[0]].sections, parsed[other].sections):
				# Keep it (it may hold changes the surviving file lacks) instead of letting the next write replace it.
				if not _set_aside(candidates[0], ".unused"):
					return
				parsed.erase(candidates[0])
				break
	# Keep every unreadable save.json or .previous aside first, whichever file loads, so a later
	# write can never rename or replace it. Half-written temporary files hold nothing new.
	for path in candidates.slice(1):
		if parsed.has(path) and parsed[path] == null:
			set_aside = true
			parsed.erase(path)
			if not _set_aside(path):
				return
	for index in candidates.size():
		var path: String = candidates[index]
		var envelope = parsed.get(path)
		if not envelope is Dictionary:
			continue
		_raw = envelope.sections
		_loaded_schema = int(envelope.schema)
		_loaded_from = path
		if index == 0:
			# Complete the interrupted atomic promotion immediately so a subsequent truncated .tmp
			# cannot leave the recovered data exposed.
			if FileAccess.file_exists(save_path) and DirAccess.rename_absolute(save_path, save_path + ".previous") != OK:
				saving_enabled = false
				_show(BLOCKED_NOTICE)
				return
			if DirAccess.rename_absolute(path, save_path) != OK:
				saving_enabled = false
				_show(BLOCKED_NOTICE)
				return
			_loaded_from = save_path
		elif index == 2:
			_show(RESTORED_NOTICE)
		return
	if set_aside:
		_show(SET_ASIDE_NOTICE)

## True if `newer` holds every section of `older` at the same or a later version.
func _covers(newer: Dictionary, older: Dictionary) -> bool:
	for name in older:
		if not newer.has(name) or newer[name].version < older[name].version:
			return false
	return true

## Returns the envelope, null if unreadable, or SCHEMA + 1 if written by a newer game.
func parse_file(path: String):
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return null
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK: # Quiet: a damaged save is expected input, not an engine error.
		return null
	var envelope = json.data
	if typeof(envelope) != TYPE_DICTIONARY or envelope.get("format") != FORMAT:
		return null
	var schema = envelope.get("schema")
	if typeof(schema) != TYPE_FLOAT or not is_finite(schema) or schema != floorf(schema) or schema < 1:
		return null
	if schema > SCHEMA:
		return SCHEMA + 1
	var sections = envelope.get("sections")
	if typeof(sections) != TYPE_DICTIONARY:
		return null
	for name in sections:
		var section = sections[name]
		if typeof(section) != TYPE_DICTIONARY or not section.has("data"):
			return null
		var version = section.get("version")
		if typeof(version) != TYPE_FLOAT or not is_finite(version) or version != floorf(version) or version < 1:
			return null
	return envelope

## Registers a section and returns its current data (loaded, migrated or the default).
## validate(data) -> bool. migrate(from_version: int, data) -> migrated data or null.
func register(name: String, version: int, default_data, validate: Callable, migrate := Callable()):
	var section := {"version": version, "default": default_data, "validate": validate, "migrate": migrate,
		"data": _copy(default_data), "locked": false}
	_sections[name] = section
	if not _raw.has(name):
		return _copy(section.data)
	var stored_version := int(_raw[name].version)
	var data = _copy(_raw[name].data)
	if stored_version > version:
		section.locked = true # Written by a newer game: keep it untouched and never overwrite it.
		return _copy(section.data)
	if stored_version < version:
		data = migrate.call(stored_version, data) if migrate.is_valid() else null
	if data != null and validate.call(data):
		section.data = data
		if stored_version < version:
			_migrated[name] = stored_version
			_dirty = true # Upgrade on the next write.
	else:
		# Keep what could not be used, untouched, beside the section; the feature starts fresh.
		var kept := name + ".unreadable"
		var n := 1
		while _raw.has(kept):
			n += 1
			kept = name + ".unreadable-%d" % n
		_raw[kept] = _raw[name]
		_raw.erase(name)
	return _copy(section.data)

func get_section(name: String):
	return _copy(_sections[name].data) if _sections.has(name) else null

## True when startup loaded an existing supported save, including one recovered from backup.
func has_loaded_profile() -> bool:
	return _loaded_schema > 0

## True when set_section(name, ...) would be accepted and written: registered, not locked by a
## newer game version, and saving enabled. Read-only: changes nothing.
func can_write(name: String) -> bool:
	return saving_enabled and _sections.has(name) and not _sections[name].locked

## Stores new data for a registered section. Returns false if it was refused.
func set_section(name: String, data) -> bool:
	if not saving_enabled:
		return false
	if not _sections.has(name):
		push_warning("Save section '%s' is not registered" % name)
		return false
	var section: Dictionary = _sections[name]
	if section.locked or not section.validate.call(data):
		return false
	section.data = _copy(data)
	_dirty = true
	if _write_timer < 0:
		_write_timer = WRITE_DELAY
	return true

## Writes immediately if anything changed. Returns true when the file is current.
func flush() -> bool:
	if not saving_enabled:
		return false
	return not _dirty or _commit({})

## Validate and promote related section changes together. Publish the drafts only after promotion.
func commit_sections(drafts: Dictionary) -> bool:
	if drafts.is_empty():
		return false
	for name in drafts:
		if not can_write(name) or not _sections[name].validate.call(drafts[name]):
			return false
	return _commit(drafts)

func _commit(drafts: Dictionary) -> bool:
	var current := _save_snapshot()
	if "" in current or current != _disk_snapshot:
		saving_enabled = false
		_write_timer = -1.0
		_show(STALE_NOTICE)
		return false
	var sections := _raw.duplicate(true)
	for name in _sections:
		var section: Dictionary = _sections[name]
		if not section.locked:
			sections[name] = {"version": section.version, "data": _copy(drafts.get(name, section.data))}
	var envelope := {"format": FORMAT, "schema": SCHEMA, "written_at": Time.get_datetime_string_from_system(true),
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")), "sections": sections}
	var text := JSON.stringify(envelope, "\t")
	if not _write(text):
		saving_enabled = false
		_show(WRITE_FAILED_NOTICE)
		return false
	for name in drafts:
		_sections[name].data = _copy(sections[name].data)
	_raw = sections
	# Remember our own commit. A different writer may already have touched the disk again.
	_disk_snapshot = PackedStringArray([text.sha256_text(), current[0] if current[0] != "-" else current[1], "-"])
	_loaded_schema = SCHEMA
	_loaded_from = save_path
	_migrated.clear()
	_dirty = false
	_write_timer = -1.0
	return true

## Compare contents, since two writes can share a timestamp and the same file length.
## "-" represents absence. An empty hash means an existing file could not be read.
func _save_snapshot() -> PackedStringArray:
	var snapshot := PackedStringArray()
	for path: String in [save_path, save_path + ".previous", save_path + ".tmp"]:
		snapshot.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "-")
	return snapshot

## Write sequence. If it stops at any point, load_save() still finds a complete save:
## 1 write .tmp  2 verify .tmp  3 back up a pre-upgrade original once  4 save.json -> .previous
## 5 .tmp -> save.json.
func _write(text: String) -> bool:
	var temporary := save_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if parse_file(temporary) == null:
		DirAccess.remove_absolute(temporary)
		return false
	# Last line of defense if files changed after loading (for example another copy of the game):
	# never rename or replace a file written by a newer game.
	for existing in [save_path, save_path + ".previous"]:
		if FileAccess.file_exists(existing) and parse_file(existing) is int:
			DirAccess.remove_absolute(temporary)
			return false
	# Before the first write after an upgrade, keep the original once (never overwritten).
	var backups: Array[String] = []
	if _loaded_schema > 0 and _loaded_schema < SCHEMA:
		backups.append(save_path + ".pre-schema%d" % SCHEMA)
	for name in _migrated:
		backups.append(save_path + ".pre-%s-v%d" % [name, _migrated[name]])
	var backup_source := _loaded_from if _loaded_from != "" and FileAccess.file_exists(_loaded_from) else save_path
	for backup in backups:
		if backup_source != "" and FileAccess.file_exists(backup_source) and not FileAccess.file_exists(backup):
			if DirAccess.copy_absolute(backup_source, backup + ".tmp") != OK or DirAccess.rename_absolute(backup + ".tmp", backup) != OK:
				if FileAccess.file_exists(backup + ".tmp"):
					DirAccess.remove_absolute(backup + ".tmp")
				DirAccess.remove_absolute(temporary)
				return false
	if FileAccess.file_exists(save_path) and DirAccess.rename_absolute(save_path, save_path + ".previous") != OK:
		DirAccess.remove_absolute(temporary)
		return false
	return DirAccess.rename_absolute(temporary, save_path) == OK

func _set_aside(path: String, suffix := ".unreadable") -> bool:
	var target := path + suffix
	var n := 1
	while FileAccess.file_exists(target):
		n += 1
		target = path + suffix + "-%d" % n
	if DirAccess.rename_absolute(path, target) == OK:
		return true
	saving_enabled = false
	_show(BLOCKED_NOTICE)
	return false

func _process(delta: float) -> void:
	if _write_timer >= 0:
		_write_timer -= delta
		if _write_timer < 0:
			flush()
	if _notice_timer > 0:
		_notice_timer -= delta
		if _notice_timer <= 0 and _label != null:
			_label.hide()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		close_profile()
	elif what == NOTIFICATION_PREDELETE:
		_release_profile()
	elif what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		flush()

func _show(text: String) -> void:
	notice = text
	notice_changed.emit(text)
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if _label == null:
		var layer := CanvasLayer.new()
		layer.layer = 9
		add_child(layer)
		_label = Label.new()
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.add_theme_color_override("font_color", Color(0.20, 0.19, 0.17, 1))
		_label.add_theme_font_size_override("font_size", 24)
		_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_label.offset_left = -324
		_label.offset_right = 324
		_label.offset_top = -126
		_label.offset_bottom = -36
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_label)
	_label.text = text
	_label.show()
	_notice_timer = NOTICE_SECONDS

func _copy(value):
	return value.duplicate(true) if value is Dictionary or value is Array else value
