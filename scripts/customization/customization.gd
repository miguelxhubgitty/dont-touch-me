extends Node
## Autoload "Customization" (plans/customization.md, C2): owns the player's items and equipment
## and their "customization" save section. It joins three independent parts:
##   item definitions (item_catalog.gd, items.json), inventory rules (inventory.gd) and
##   how assets look and fit (asset_catalog.gd, asset_map.json, slots.json).
## It never touches files itself: all reading and writing goes through SaveStore, inside whatever
## user:// the game runs with (the test runner's isolated profile in tests).
##
## No player UI or unlocks yet (C3, T02): only tests grant and equip. Registering the section
## writes nothing, so the game still creates no save file until something is granted.

signal equipment_changed(visible: Dictionary) # slot -> asset_id

const SECTION := "customization"
const VERSION := 1
const ItemCatalog := preload("res://scripts/customization/item_catalog.gd")
const Inventory := preload("res://scripts/customization/inventory.gd")
const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")

var catalog = ItemCatalog.shared()
var data: Dictionary = Inventory.default_data()
var _store: Node
var _lookup := func(id: String) -> Dictionary: return catalog.item(id)
var _available := func(id: String) -> bool: return is_available(id)

func _ready() -> void:
	_store = get_node_or_null("/root/SaveStore")
	if _store != null:
		data = _store.register(SECTION, VERSION, Inventory.default_data(), Inventory.validate)

## An item is usable in this build when its slot exists and its asset resolves for that slot
## (placeholders resolve only in debug builds).
func is_available(id: String) -> bool:
	var item: Dictionary = catalog.item(id)
	if item.is_empty() or AssetCatalog.slot(item.slot).is_empty():
		return false
	var asset := AssetCatalog.resolve(item.asset_id)
	return not asset.is_empty() and asset.fit.slot in ["", item.slot]

func grant(id: String, amount := 1) -> Inventory.Result:
	return _apply(Inventory.grant(data, id, amount, _lookup))

func equip(id: String) -> Inventory.Result:
	return _apply(Inventory.equip(data, id, _lookup, _available))

func unequip(slot: String) -> Inventory.Result:
	return _apply(Inventory.unequip(data, slot))

func count(id: String) -> int:
	return Inventory.count(data, id)

## slot -> asset_id for what the blob should wear now.
func visible() -> Dictionary:
	var shown := {}
	var ids := Inventory.visible_equipment(data, _lookup, _available)
	for slot in ids:
		shown[slot] = catalog.item(ids[slot]).asset_id
	return shown

## Saves and announces a successful change (a grant can make an equipped item visible again).
func _apply(result: Inventory.Result) -> Inventory.Result:
	if result == Inventory.Result.OK:
		if _store != null:
			_store.set_section(SECTION, data)
		equipment_changed.emit(visible())
	return result
