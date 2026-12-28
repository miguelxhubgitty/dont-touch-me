extends Node
## Autoload "Customization" (plans/customization.md, C2): owns the player's items and equipment
## and their "customization" save section. It joins three independent parts:
##   item definitions (item_catalog.gd, items.json), inventory rules (inventory.gd) and
##   how assets look and fit (asset_catalog.gd, asset_map.json, slots.json).
## It never touches files itself: all reading and writing goes through SaveStore, inside whatever
## user:// the game runs with (the test runner's isolated profile in tests).
##
## Development tools can seed the Wardrobe and Room menus. Registering the section writes
## nothing, so a new profile produces no save file until something is granted.

signal equipment_changed(visible: Dictionary) # slot -> asset_id
signal placement_changed

const SECTION := "customization"
const VERSION := 2
const ItemCatalog := preload("res://scripts/customization/item_catalog.gd")
const Inventory := preload("res://scripts/customization/inventory.gd")
const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const SAVE_STORE := preload("res://scripts/save_store.gd")

var catalog = ItemCatalog.shared()
var data: Dictionary = Inventory.default_data()
var player_session := false
var _store: Node
var _lookup := func(id: String) -> Dictionary: return catalog.item(id)
var _available := func(id: String) -> bool: return is_available(id)

## Developer playtest (plans/customization.md, C3 decision 6): `-- --dtm-playtest=wardrobe` grants
## every available wearable, only in a debug build whose user:// is inside DTM_TEST_PROFILE
## (tests/playtest.ps1). Anywhere else the flag is ignored, so a player's save is never touched.
const PLAYTEST_FLAG := "--dtm-playtest=wardrobe"
const NIGHTCAP := "nightcap"
const STARTER_FURNITURE := ["bed-demo", "stool-stock-demo"]
const CONTENT_STARTERS := ["day-cap", "woven-mat"]
const CONTENT_REWARDS := ["soft-scarf", "side-table"]

func _ready() -> void:
	_store = get_node_or_null("/root/SaveStore")
	if _store != null and _store.duel_only:
		_store = null
		return
	if _store != null:
		data = _store.register(SECTION, VERSION, Inventory.default_data(), Inventory.validate, migrate_layout)
	var desktop := OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos")
	var mobile := OS.has_feature("android") or OS.has_feature("ios")
	player_session = (SAVE_STORE.web_profile_locked() or player_platform(OS.has_feature("editor"), OS.has_feature("windows"), \
		OS.has_feature("dtm_alpha"), desktop, mobile, SAVE_STORE.uses_native_profile_lock())) \
		and not developer_profile() and (STARTER_FURNITURE + [NIGHTCAP]).all(_player_asset_ready)
	var combined := "--dtm-playtest=combined" in OS.get_cmdline_user_args()
	if PLAYTEST_FLAG in OS.get_cmdline_user_args() or combined:
		if developer_profile():
			for id in catalog.items:
				if id != NIGHTCAP and id not in CONTENT_REWARDS and id not in CONTENT_STARTERS \
					and (combined or catalog.item(id).kind == "wearable") and count(id) == 0 and is_available(id):
					grant(id)
			print("Wardrobe playtest: placeholder items granted in the isolated profile ", OS.get_user_data_dir())
		elif not player_session:
			push_warning("Ignoring %s: it needs a debug build and an isolated profile (tests/playtest.ps1)" % PLAYTEST_FLAG)

## Keep production entry separate from the debug grant path. No implicit Web opt-in.
static func player_platform(editor: bool, windows: bool, alpha: bool, desktop: bool, mobile: bool, native_lock: bool) -> bool:
	if editor:
		return windows and native_lock
	return alpha and (mobile or (desktop and native_lock))

static func playtest_allowed(debug_build: bool, profile: String, user_dir: String) -> bool:
	profile = profile.replace("\\", "/").trim_suffix("/")
	return debug_build and profile != "" and user_dir.replace("\\", "/").to_lower().begins_with(profile.to_lower() + "/")

static func developer_profile() -> bool:
	return playtest_allowed(OS.is_debug_build(), OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir())

static func discovery_playtest() -> bool:
	return ("--dtm-playtest=discovery" in OS.get_cmdline_user_args() or "--dtm-discovery" in OS.get_cmdline_user_args()) \
		and OS.has_feature("editor") and SAVE_STORE.uses_native_profile_lock() \
		and developer_profile()

func _player_asset_ready(id: String) -> bool:
	var item: Dictionary = catalog.item(id)
	var asset := AssetCatalog.resolve(item.get("asset_id", ""))
	return asset.get("shippable", false) and asset.fit.slot == item.slot

func grant_move_in_items() -> void:
	if not player_session or not can_change():
		return
	var draft := data.duplicate(true)
	for id: String in STARTER_FURNITURE + CONTENT_STARTERS:
		if not draft.owned.has(id) and _player_asset_ready(id) and Inventory.grant(draft, id, 1, _lookup) != Inventory.Result.OK:
			return
	if draft != data and _store.commit_sections({SECTION: draft}):
		data = draft
		announce_reward()

func migrate_layout(from_version: int, previous):
	if from_version != 1 or not Inventory.validate(previous):
		return null
	var updated: Dictionary = previous.duplicate(true)
	var id = updated.placed.get(Inventory.FLOOR_LEFT)
	if id is String:
		var item: Dictionary = catalog.item(id)
		if item.get("kind") == "furniture" and item.get("slot") == Inventory.FLOOR_LEFT:
			updated.placed[Inventory.FLOOR_LEFT] = {"item": id, "anchor": null}
	return updated

## True when changes can be kept (see _change). Read-only.
func can_change() -> bool:
	return _store != null and _store.can_write(SECTION)

func display_name(id: String) -> String:
	return catalog.display_name(id)

## Rows for the wardrobe panel: [{slot, items: [ids sorted by name], worn: id or ""}], in slot order,
## only slots with an owned, available wearable. Unknown and unavailable items stay in the save, unlisted.
func wardrobe() -> Array:
	var worn := Inventory.visible_equipment(data, _lookup, _available)
	var rows := []
	for slot in AssetCatalog.slots():
		var ids := []
		for id in data.owned:
			var item: Dictionary = catalog.item(id) if typeof(id) == TYPE_STRING else {}
			if not item.is_empty() and item.kind == "wearable" and item.slot == slot and count(id) > 0 and is_available(id):
				ids.append(id)
		if not ids.is_empty():
			ids.sort_custom(func(a, b): return display_name(a).naturalnocasecmp_to(display_name(b)) < 0)
			rows.append({"slot": slot, "items": ids, "worn": worn.get(slot, "")})
	return rows

## An item is usable in this build when its slot exists and its asset resolves for that slot
## (placeholders resolve only in debug builds).
func is_available(id: String) -> bool:
	if id == NIGHTCAP and not (player_session or discovery_playtest()):
		return false
	var item: Dictionary = catalog.item(id)
	if item.is_empty():
		return false
	var asset := AssetCatalog.resolve(item.asset_id)
	if asset.is_empty() or (not asset.shippable and not developer_profile()):
		return false
	if item.kind == "furniture":
		return item.slot == Inventory.FLOOR_LEFT and asset.fit.slot == item.slot
	if AssetCatalog.slot(item.slot).is_empty():
		return false
	return asset.fit.slot in ["", item.slot]

func furniture_options() -> Array:
	return data.owned.keys().filter(func(id): return id is String and count(id) > 0 and catalog.item(id).get("kind") == "furniture" and is_available(id))

func visible_placement() -> String:
	return Inventory.visible_placement(data, _lookup, _available)

func place_furniture(id: String) -> Inventory.Result:
	if id == visible_placement():
		return Inventory.Result.OK
	return _change(func(draft): return Inventory.place(draft, Inventory.FLOOR_LEFT, id, _lookup, _available), true)

func visible_room() -> Dictionary:
	return Inventory.visible_room(data, _lookup, _available)

func available_to_place(id: String) -> int:
	return maxi(0, count(id) - Inventory.allocated(data, id))

func save_room_placement(key: String, id: String, anchor: Vector2) -> Inventory.Result:
	if key.is_empty():
		key = "room-" + Crypto.new().generate_random_bytes(12).hex_encode()
		if data.placed.has(key):
			return Inventory.Result.BAD_DATA
	elif not visible_room().has(key):
		return Inventory.Result.BAD_DATA
	return _change(func(draft): return Inventory.move_or_add(draft, key, id, anchor, _lookup, _available), true)

func remove_room_placement(key: String) -> Inventory.Result:
	if not visible_room().has(key):
		return Inventory.Result.BAD_DATA
	return _change(func(draft):
		draft.placed.erase(key)
		return Inventory.Result.OK, true)

func grant(id: String, amount := 1) -> Inventory.Result:
	return _change(func(draft): return Inventory.grant(draft, id, amount, _lookup))

## One-time earned item. Save the caller's receipt in the same envelope as the inventory.
func commit_reward(id: String, sections: Dictionary) -> bool:
	if _store == null or not is_available(id):
		return false
	var draft := data.duplicate(true)
	if count(id) == 0 and Inventory.grant(draft, id, 1, _lookup) != Inventory.Result.OK:
		return false
	var drafts := sections.duplicate()
	drafts[SECTION] = draft
	if not _store.commit_sections(drafts):
		return false
	data = draft
	return true

func announce_reward() -> void:
	equipment_changed.emit(visible())
	placement_changed.emit()

func equip(id: String) -> Inventory.Result:
	return _change(func(draft): return Inventory.equip(draft, id, _lookup, _available))

func unequip(slot: String) -> Inventory.Result:
	return _change(func(draft): return Inventory.unequip(draft, slot))

func count(id: String) -> int:
	return Inventory.count(data, id)

## slot -> asset_id for what the blob should wear now.
func visible() -> Dictionary:
	var shown := {}
	var ids := Inventory.visible_equipment(data, _lookup, _available)
	for slot in ids:
		shown[slot] = catalog.item(ids[slot]).asset_id
	return shown

## Applies a change to a copy and keeps it only if SaveStore accepts it for writing, so a change
## that would be lost on the next launch is refused (SAVE_REFUSED) rather than reported as done.
## A grant can make an equipped item visible again, so every kept change announces the equipment.
func _change(operation: Callable, room_only := false) -> Inventory.Result:
	var draft := data.duplicate(true)
	var result: Inventory.Result = operation.call(draft)
	if result != Inventory.Result.OK:
		return result
	if _store == null or not _store.saving_enabled or not _store.set_section(SECTION, draft):
		return Inventory.Result.SAVE_REFUSED
	data = draft
	if not room_only:
		equipment_changed.emit(visible())
	placement_changed.emit()
	return result
