extends SceneTree
## Customization C2 regression (plans/customization.md): item catalog, inventory rules, the
## Customization autoload and its save section. Saves use their own folders inside the per-run temp
## profile; tests/run.ps1's profile guard keeps this off real player data.

const ItemCatalog := preload("res://scripts/customization/item_catalog.gd")
const Inventory := preload("res://scripts/customization/inventory.gd")
const Customization := preload("res://scripts/customization/customization.gd")
const Store := preload("res://scripts/save_store.gd")
const R := Inventory.Result
const ROOT := "user://customization-tests"
var failures := 0
var checks := 0
var case_number := 0
var nodes: Array[Node] = []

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

func run() -> void:
	check(Customization.player_platform(true, true, false, true, false, true), "Windows source route")
	check(Customization.player_platform(false, true, true, true, false, true), "Opted-in Windows export")
	check(not Customization.player_platform(false, true, true, true, false, false), "Desktop needs lock")
	check(not Customization.player_platform(false, true, false, true, false, true), "Ordinary export stays unchanged")
	check(Customization.player_platform(false, false, true, false, true, false), "Opted-in mobile route")
	check(not Customization.player_platform(false, false, true, false, false, false), "No unqualified Web route")
	catalog_rules()
	game_catalog()
	inventory_rules()
	furniture_rules()
	furniture_save_gate()
	visibility_rules()
	validator_rules()
	autoload_state()
	persistence_round_trip()
	room_layout_round_trip()
	unknown_data_survives_writes()
	invalid_section_is_kept()
	refused_saves_are_not_reported()
	for node in nodes:
		node.free()
	print("Customization inventory checks: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)

# --- Item definitions ----------------------------------------------------------------------------

func catalog_rules() -> void:
	var catalog = ItemCatalog.from_data({"version": 1, "items": {
		"good-hat": {"kind": "wearable", "slot": "head", "asset_id": "a", "tags": ["hat"]},
		"Bad_ID": {"kind": "wearable", "slot": "head", "asset_id": "a"},
		"lamp": {"kind": "furniture", "slot": "floor_left", "asset_id": "a"},
		"no-asset": {"kind": "wearable", "slot": "head"},
		"bad-tags": {"kind": "wearable", "slot": "head", "asset_id": "a", "tags": "hat"},
		"not-object": 3}})
	check(catalog.items.keys() == ["good-hat", "lamp"], "both supported item kinds are read")
	check(catalog.problems.size() == 4, "each skipped entry is reported (%d)" % catalog.problems.size())
	check(catalog.item("good-hat").slot == "head" and catalog.item("missing").is_empty(), "lookup by id")
	var copy: Dictionary = catalog.item("good-hat")
	copy.tags.append("changed")
	check(catalog.item("good-hat").tags == ["hat"], "lookups return copies")
	check(not ItemCatalog.from_data({"version": 2, "items": {}}).problems.is_empty(), "unknown catalog version refused")
	check(not ItemCatalog.from_file("res://tests/no-such-items.json").problems.is_empty(), "missing file reported, not fatal")
	for id in ["a", "hat-1", "x9"]:
		check(ItemCatalog.is_valid_id(id), "valid id " + id)
	for id in ["", "-a", "a-", "A", "a_b", "a b", "a".repeat(64), 7]:
		check(not ItemCatalog.is_valid_id(id), "invalid id " + str(id))

func game_catalog() -> void:
	var catalog = ItemCatalog.shared()
	check(catalog.problems.is_empty(), "items.json reads cleanly: %s" % str(catalog.problems))
	check(catalog.item("hat-stock-demo").asset_id == "wear-hat-demo" and catalog.item("hat-stock-demo").slot == "head", "first item is the placeholder hat on head")
	check(ItemCatalog.DEFAULT_PATH.begins_with("res://"), "catalog path is project-relative")

# --- Inventory rules (pure: a fake catalog, no files or assets) -------------------------------------

var fake := {"hat": {"kind": "wearable", "slot": "head", "asset_id": "x"},
	"cap": {"kind": "wearable", "slot": "head", "asset_id": "y"},
	"glasses": {"kind": "wearable", "slot": "face", "asset_id": "z"},
	"lamp": {"kind": "furniture", "slot": "floor_left", "asset_id": "w"},
	"ghost": {"kind": "wearable", "slot": "neck", "asset_id": "missing"}}
var lookup := func(id: String) -> Dictionary: return fake.get(id, {})
var available := func(id: String) -> bool: return id != "ghost"

func furniture_save_gate() -> void:
	var path := new_case()
	var game := launch(path)
	var store = game[0]
	var custom = game[1]
	var equipment_events := [0]
	custom.equipment_changed.connect(func(_visible): equipment_events[0] += 1)
	check(custom.grant("stool-stock-demo") == R.OK and store.flush(), "stock stool is owned in the isolated profile")
	var before := FileAccess.get_file_as_string(path)
	equipment_events[0] = 0
	store.saving_enabled = false
	check(custom.place_furniture("stool-stock-demo") == R.SAVE_REFUSED, "room uses the existing save gate")
	check(custom.data.placed.is_empty() and FileAccess.get_file_as_string(path) == before, "refused room placement changes no state or file")
	store.saving_enabled = true
	check(custom.place_furniture("stool-stock-demo") == R.OK, "saved room placement succeeds")
	check(equipment_events[0] == 0 and custom.data.equipped.is_empty(), "room placement does not notify or change equipment")

func furniture_rules() -> void:
	var data := Inventory.default_data()
	check(Inventory.place(data, "wall", "lamp", lookup, available) == R.WRONG_SLOT, "reserved slots cannot be changed")
	check(Inventory.place(data, "floor_left", "lamp", lookup, available) == R.NOT_OWNED, "cannot place unowned furniture")
	Inventory.grant(data, "lamp", 1, lookup)
	data.placed["future_slot"] = "lamp"
	check(Inventory.place(data, "floor_left", "lamp", lookup, available) == R.BAD_COUNT, "placement cannot allocate the same unit twice")
	data.placed["future_slot"] = "unknown"
	data.placed["floor_left"] = "future-lamp"
	check(Inventory.place(data, "floor_left", "", lookup, available) == R.OK and data.placed.floor_left == "future-lamp", "Empty preserves hidden placement")
	check(Inventory.place(data, "floor_left", "lamp", lookup, available) == R.OK and Inventory.visible_placement(data, lookup, available) == "lamp", "owned item can replace a placement explicitly")
	check(Inventory.place(data, "floor_left", "", lookup, available) == R.OK and data.placed == {"future_slot": "unknown"}, "removal preserves unrelated keys")

func inventory_rules() -> void:
	var data := Inventory.default_data()
	check(Inventory.grant(data, "nope", 1, lookup) == R.UNKNOWN_ITEM, "grant unknown item refused")
	check(Inventory.grant(data, "hat", 0, lookup) == R.BAD_COUNT, "grant of zero refused")
	check(Inventory.grant(data, "hat", 1, lookup) == R.OK and Inventory.count(data, "hat") == 1, "grant one")
	check(Inventory.grant(data, "hat", 500, lookup) == R.OK and Inventory.count(data, "hat") == Inventory.MAX_COUNT, "counts cap at 99")
	check(Inventory.equip(data, "cap", lookup, available) == R.NOT_OWNED, "equip unowned refused")
	check(Inventory.equip(data, "nope", lookup, available) == R.UNKNOWN_ITEM, "equip unknown refused")
	Inventory.grant(data, "lamp", 1, lookup)
	check(Inventory.equip(data, "lamp", lookup, available) == R.WRONG_KIND, "furniture cannot be worn")
	Inventory.grant(data, "ghost", 1, lookup)
	check(Inventory.equip(data, "ghost", lookup, available) == R.UNAVAILABLE, "unavailable item cannot be newly worn")
	check(Inventory.equip(data, "hat", lookup, available) == R.OK and data.equipped == {"head": "hat"}, "equip hat")
	Inventory.grant(data, "cap", 1, lookup)
	check(Inventory.equip(data, "cap", lookup, available) == R.OK and data.equipped == {"head": "cap"}, "one item per slot: cap replaces hat")
	check(Inventory.count(data, "hat") == 99, "replacing does not consume the hat")
	Inventory.grant(data, "glasses", 1, lookup)
	Inventory.equip(data, "glasses", lookup, available)
	check(Inventory.unequip(data, "head") == R.OK and data.equipped == {"face": "glasses"}, "unequip only that slot")
	check(Inventory.unequip(data, "back") == R.OK, "unequipping an empty slot is harmless")
	data.owned["odd"] = "lots"
	fake["odd"] = {"kind": "wearable", "slot": "back", "asset_id": "q"}
	check(Inventory.grant(data, "odd", 1, lookup) == R.BAD_DATA and data.owned.odd == "lots", "an unreadable count is kept, not overwritten")
	check(Inventory.equip(data, "odd", lookup, available) == R.NOT_OWNED, "an unreadable count does not count as owned")
	fake.erase("odd")

func visibility_rules() -> void:
	var data := {"owned": {"hat": 1, "glasses": 1, "ghost": 1, "future-scarf": 2}, "placed": {},
		"equipped": {"head": "hat", "face": "glasses", "neck": "ghost", "tail": "future-scarf", "back": 4}}
	var before := data.duplicate(true)
	check(Inventory.visible_equipment(data, lookup, available) == {"head": "hat", "face": "glasses"}, "only known, owned, available items in their own slot are shown")
	data.equipped["face"] = "hat"
	check(not Inventory.visible_equipment(data, lookup, available).has("face"), "an item saved in another slot is not shown there")
	data.equipped["face"] = "glasses"
	data.owned.erase("glasses")
	check(not Inventory.visible_equipment(data, lookup, available).has("face"), "an unowned equipped item is not shown")
	data.owned["glasses"] = 1
	check(data == before, "showing changes no data")
	Inventory.grant(data, "hat", 1, lookup)
	Inventory.equip(data, "glasses", lookup, available)
	Inventory.unequip(data, "head")
	check(data.owned["future-scarf"] == 2 and data.equipped.tail == "future-scarf" and data.equipped.neck == "ghost" and data.equipped.back == 4,
		"operations never remove unknown or unavailable entries")

func validator_rules() -> void:
	check(Inventory.validate(Inventory.default_data()), "default data is valid")
	check(Inventory.validate({"owned": {"x": "odd"}, "equipped": {"tail": 3}, "placed": {"a": 1}, "extra": true}), "odd entries and extra keys are accepted (kept, judged when used)")
	for bad in [null, [], {"owned": {}}, {"owned": [], "equipped": {}, "placed": {}}, {"owned": {}, "equipped": "x", "placed": {}}]:
		check(not Inventory.validate(bad), "invalid containers refused: " + str(bad))

# --- Autoload and save section --------------------------------------------------------------------

func new_case() -> String:
	case_number += 1
	var dir := "%s/case-%d" % [ROOT, case_number]
	DirAccess.make_dir_recursive_absolute(dir)
	return dir + "/save.json"

## A game launch against one save file: a fresh SaveStore, then a fresh Customization registering with it.
func launch(path: String) -> Array:
	for node in nodes:
		if node.get_script() == Store and node.save_path == path:
			node.close_profile()
	var store = Store.new()
	store.save_path = path
	store.name = "Store%d" % nodes.size()
	nodes.append(store)
	store.load_save()
	var custom = Customization.new()
	nodes.append(custom)
	custom._store = store
	custom.data = store.register(Customization.SECTION, Customization.VERSION, Inventory.default_data(), Inventory.validate, custom.migrate_layout)
	return [store, custom]

func autoload_state() -> void:
	var autoload := root.get_node_or_null("Customization")
	check(autoload != null and autoload.get_script() == Customization, "Customization autoload is registered")
	var names := root.get_children().map(func(node): return node.name)
	check(names.find("SaveStore") >= 0 and names.find("SaveStore") < names.find("Customization"), "SaveStore loads before Customization")
	check(autoload != null and autoload.data == Inventory.default_data() and autoload.visible().is_empty(), "nothing owned or worn in a fresh profile")
	check(not FileAccess.file_exists("user://save.json"), "registering the section creates no save file")
	check(autoload != null and autoload.is_available("hat-stock-demo"), "placeholder hat is available in debug and test builds")
	check(autoload != null and not autoload.is_available("no-such-item"), "unknown items are unavailable")

func persistence_round_trip() -> void:
	var path := new_case()
	var first := launch(path)
	var custom = first[1]
	var shown := []
	custom.equipment_changed.connect(func(visible): shown.append(visible))
	check(custom.equip("hat-stock-demo") == R.NOT_OWNED, "cannot wear before owning")
	check(custom.grant("hat-stock-demo") == R.OK and custom.equip("hat-stock-demo") == R.OK, "own and wear the hat")
	check(shown.back() == {"head": "wear-hat-demo"}, "equipment_changed reports slot -> asset_id")
	check(first[0].flush() and FileAccess.file_exists(path), "the change is written")
	var second := launch(path)
	check(second[1].data.owned == {"hat-stock-demo": 1.0} and second[1].visible() == {"head": "wear-hat-demo"}, "relaunch restores owned and worn items")
	check(second[1].unequip("head") == R.OK and second[0].flush(), "take it off and save")
	var third := launch(path)
	check(third[1].visible().is_empty() and third[1].count("hat-stock-demo") == 1, "relaunch keeps it owned and off")

func unknown_data_survives_writes() -> void:
	var path := new_case()
	var saved := {"owned": {"hat-stock-demo": 1, "future-scarf": 2, "odd": "lots"},
		"equipped": {"head": "hat-stock-demo", "neck": "future-scarf", "tail": "future-bow"},
		"placed": {"floor_left": "future-lamp"}, "future_key": {"kept": true}}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format": "dtm-save", "schema": 1, "sections": {"customization": {"version": 1, "data": saved}}}))
	file.close()
	var game := launch(path)
	check(game[1].visible() == {"head": "wear-hat-demo"}, "only the known hat is shown")
	game[1].grant("hat-stock-demo")
	check(game[0].flush(), "write after a change")
	var written = JSON.parse_string(FileAccess.get_file_as_string(path)).sections.customization.data
	saved.owned["hat-stock-demo"] = 2
	check(JSON.stringify(written, "", true) == JSON.stringify(as_json(saved), "", true), "unknown items, slots, counts, placed data and keys are written back unchanged")
	check(game[0].notice == "", "no notice for a newer catalog's items")

func room_layout_round_trip() -> void:
	var path := new_case()
	var saved := {"owned": {"bed-demo": 1, "stool-stock-demo": 1}, "equipped": {},
		"placed": {"floor_left": "bed-demo", "future_slot": "unknown"}}
	write_file(path, {"format": "dtm-save", "schema": 1, "sections": {"customization": {"version": 1, "data": saved}}})
	var game := launch(path)
	var custom = game[1]
	check(custom.visible_room() == {"floor_left": {"item": "bed-demo", "anchor": null}}, "v1 bed keeps its authored location")
	check(custom.save_room_placement("floor_left", "bed-demo", Vector2(0.5, 0.74)) == R.OK, "move migrated placement in place")
	check(custom.save_room_placement("", "stool-stock-demo", Vector2(0.19, 0.7)) == R.OK, "add second piece")
	check(custom.save_room_placement("", "stool-stock-demo", Vector2(0.81, 0.7)) == R.BAD_COUNT, "cannot exceed owned furniture count")
	check(custom.grant("stool-stock-demo") == R.OK and custom.save_room_placement("", "stool-stock-demo", Vector2(0.81, 0.7)) == R.OK,
		"owning two copies gives two independent stool placements")
	check(game[0].flush(), "write room layout")
	var reloaded = launch(path)[1]
	check(as_json(reloaded.visible_room()) == as_json(custom.visible_room()) and reloaded.visible_room().size() == 3, "relaunch restores exact placement identities and positions")
	check(reloaded.data.placed.future_slot == "unknown", "migration and layout writes retain unknown placements")
	check(reloaded.remove_room_placement("future_slot") == R.BAD_DATA, "editor cannot remove unknown placements")

func invalid_section_is_kept() -> void:
	var path := new_case()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format": "dtm-save", "schema": 1, "sections": {"customization": {"version": 1, "data": {"owned": []}}}}))
	file.close()
	var game := launch(path)
	check(game[1].data == Inventory.default_data(), "an unreadable section starts empty")
	game[1].grant("hat-stock-demo")
	game[0].flush()
	var sections = JSON.parse_string(FileAccess.get_file_as_string(path)).sections
	check(sections.has("customization.unreadable") and sections["customization.unreadable"].data == {"owned": []}, "the unreadable section is kept beside the new one, untouched")

func write_file(path: String, envelope: Dictionary) -> String:
	var text := JSON.stringify(envelope)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return text

## Every refused change leaves memory, signal and file as they were (the C2 review fix).
func expect_refused(game: Array, path: String, text: String, label: String) -> void:
	var custom = game[1]
	var before: Dictionary = custom.data.duplicate(true)
	var signals := [0]
	custom.equipment_changed.connect(func(_visible): signals[0] += 1)
	check(custom.grant("hat-stock-demo") == R.SAVE_REFUSED, label + ": grant refused")
	check(custom.unequip("head") == R.SAVE_REFUSED, label + ": unequip refused")
	check(custom.equip("hat-stock-demo") == R.NOT_OWNED, label + ": nothing owned to wear")
	check(custom.data == before and custom.count("hat-stock-demo") == 0, label + ": data unchanged")
	check(signals[0] == 0, label + ": no equipment_changed for a refused change")
	game[0].flush()
	check(FileAccess.get_file_as_string(path) == text, label + ": save file untouched")

func refused_saves_are_not_reported() -> void:
	var newer_data := {"wardrobe": {"hat-stock-demo": {"count": 1, "worn": true}}}
	var path := new_case()
	var text := write_file(path, {"format": "dtm-save", "schema": 1, "sections": {"customization": {"version": Customization.VERSION + 1, "data": newer_data}}})
	var game := launch(path)
	check(game[1].data == Inventory.default_data() and game[1].visible().is_empty(), "newer section: nothing read or shown")
	expect_refused(game, path, text, "newer section")
	game[0].register("other", 1, {}, func(d): return d is Dictionary)
	game[0].set_section("other", {"x": 1})
	check(game[0].flush(), "newer section: other sections still save")
	var written = JSON.parse_string(FileAccess.get_file_as_string(path)).sections
	check(written.customization == as_json({"version": Customization.VERSION + 1, "data": newer_data}) and written.other.data == {"x": 1.0}, "newer section: written back unchanged beside other data")

	path = new_case()
	text = write_file(path, {"format": "dtm-save", "schema": 2, "sections": {"customization": {"version": 1, "data": {"owned": {"hat-stock-demo": 1}, "equipped": {}, "placed": {}}}}})
	game = launch(path)
	check(not game[0].saving_enabled and game[1].data == Inventory.default_data(), "newer save file: nothing read, saving stopped")
	expect_refused(game, path, text, "newer save file")

	path = new_case()
	game = launch(path)
	game[0].saving_enabled = false # As after a failed or blocked write.
	expect_refused(game, path, "", "saving stopped")
	check(not FileAccess.file_exists(path), "saving stopped: no file created")

	var detached = Customization.new()
	nodes.append(detached)
	check(detached.grant("hat-stock-demo") == R.SAVE_REFUSED and detached.data == Inventory.default_data(), "no SaveStore: changes refused")

func as_json(value):
	return JSON.parse_string(JSON.stringify(value))
