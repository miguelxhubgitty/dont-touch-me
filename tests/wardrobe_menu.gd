extends SceneTree

const WardrobeMenu := preload("res://scripts/customization/wardrobe_menu.gd")
const Customization := preload("res://scripts/customization/customization.gd")
const ItemCatalog := preload("res://scripts/customization/item_catalog.gd")
const HAT := "hat-stock-demo"
var failures := 0

class MenuHost extends Node:
	func connect_menu_button(_button: BaseButton, _action: Callable) -> void:
		pass

func _initialize() -> void:
	if not Customization.playtest_allowed(true, OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir()):
		printerr("FAIL: wardrobe suite needs an isolated profile")
		quit(1)
		return
	run.call_deferred()

func check(result: bool, message: String) -> void:
	if not result:
		failures += 1
		printerr("FAIL: " + message)

func run() -> void:
	var customization := root.get_node("Customization")
	var store := root.get_node("SaveStore")
	var host := MenuHost.new()
	var menu := WardrobeMenu.new()
	menu.setup(customization, host)
	root.add_child(host)
	host.add_child(menu)
	check(not menu.has_items(), "fresh profile has no Wardrobe entry")
	check(customization.grant(HAT) == 0, "debug stock item is available")
	customization.data.owned["unknown"] = 1
	customization.data.equipped["head"] = "unknown"
	menu.refresh()
	check(menu.tiles.keys() == ["head/", "head/" + HAT], "only available owned items have a tile")
	check(menu.tiles["head/"].button_pressed, "hidden equipment looks empty")
	menu.choose("head", "")
	check(customization.data.equipped.get("head") == "unknown", "None preserves hidden equipment")
	var catalog = ItemCatalog.from_data({"version": 1, "items": {
		"unnamed-hat": {"kind": "wearable", "slot": "head", "asset_id": "a"}}})
	check(catalog.display_name("unnamed-hat") == "Unnamed Hat", "missing name falls back to a readable id")
	check(customization.display_name("unknown") == "", "unknown items have no display name")
	var dirty: bool = store._dirty
	check(customization.can_change() and store._dirty == dirty, "save permission query is read-only")
	store.saving_enabled = false
	menu.refresh()
	check(menu.tiles["head/" + HAT].disabled and not menu.message.text.is_empty(), "locked tiles explain refusal")
	check(menu.choose("head", HAT) != 0, "locked save refuses equip")
	check(customization.data.equipped.get("head") == "unknown", "locked save preserves previous equipment")
	await process_frame
	host.free()
	for frame in range(3):
		await process_frame
	quit(1 if failures else 0)
