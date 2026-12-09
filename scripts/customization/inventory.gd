extends RefCounted
## Inventory and equipment rules (plans/customization.md, C2). Pure functions over the saved
## "customization" data: no nodes, files, textures or catalogs of its own. Callers pass
##   lookup(id) -> item definition ({} if unknown)  and  available(id) -> bool (usable in this build).
##
## Nothing here removes data it does not understand: unknown item ids, unknown slots, odd counts
## and saved room placements that are unavailable stay intact. Explicit removal clears only
## a visible placement in the supported room slot.

## SAVE_REFUSED is never returned here: Customization uses it when a change could not be saved.
enum Result { OK, UNKNOWN_ITEM, NOT_OWNED, WRONG_KIND, UNAVAILABLE, BAD_COUNT, BAD_DATA, SAVE_REFUSED, WRONG_SLOT }

const MAX_COUNT := 99
const FLOOR_LEFT := "floor_left"
const KEYS := ["owned", "equipped", "placed"]

static func default_data() -> Dictionary:
	return {"owned": {}, "equipped": {}, "placed": {}}

## Save-section validator. Checks only the containers, so one odd entry (for example from a newer
## game) never causes the whole inventory to be set aside; entries are judged when used.
static func validate(data) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	for key in KEYS:
		if typeof(data.get(key)) != TYPE_DICTIONARY:
			return false
	return true

static func count(data: Dictionary, id: String) -> int:
	var value = data.owned.get(id)
	return int(value) if _is_count(value) else 0

static func grant(data: Dictionary, id: String, amount: int, lookup: Callable) -> Result:
	if lookup.call(id).is_empty():
		return Result.UNKNOWN_ITEM
	if amount < 1:
		return Result.BAD_COUNT
	if data.owned.has(id) and not _is_count(data.owned[id]):
		return Result.BAD_DATA # Keep what is there rather than overwrite something we cannot read.
	data.owned[id] = mini(count(data, id) + amount, MAX_COUNT)
	return Result.OK

static func equip(data: Dictionary, id: String, lookup: Callable, available: Callable) -> Result:
	var item: Dictionary = lookup.call(id)
	if item.is_empty():
		return Result.UNKNOWN_ITEM
	if item.kind != "wearable":
		return Result.WRONG_KIND
	if count(data, id) < 1:
		return Result.NOT_OWNED
	if not available.call(id):
		return Result.UNAVAILABLE
	data.equipped[item.slot] = id
	return Result.OK

static func unequip(data: Dictionary, slot: String) -> Result:
	data.equipped.erase(slot)
	return Result.OK

static func place(data: Dictionary, slot: String, id: String, lookup: Callable, available: Callable) -> Result:
	if slot != FLOOR_LEFT:
		return Result.WRONG_SLOT
	if id.is_empty():
		if not visible_placement(data, lookup, available).is_empty():
			data.placed.erase(slot)
		return Result.OK
	var result := _furniture_result(data, id, lookup, available)
	if result != Result.OK:
		return result
	var allocated_elsewhere := allocated(data, id, slot)
	if allocated_elsewhere >= count(data, id):
		return Result.BAD_COUNT
	data.placed[slot] = {"item": id, "anchor": null}
	return Result.OK

static func _furniture_result(data: Dictionary, id: String, lookup: Callable, available: Callable) -> Result:
	var item: Dictionary = lookup.call(id)
	if item.is_empty():
		return Result.UNKNOWN_ITEM
	if item.kind != "furniture":
		return Result.WRONG_KIND
	if item.slot != FLOOR_LEFT:
		return Result.WRONG_SLOT
	if count(data, id) < 1:
		return Result.NOT_OWNED
	if not available.call(id):
		return Result.UNAVAILABLE
	return Result.OK

static func visible_placement(data: Dictionary, lookup: Callable, available: Callable) -> String:
	var id = _placement_item(data.placed.get(FLOOR_LEFT))
	if not id is String or count(data, id) < 1:
		return ""
	var item: Dictionary = lookup.call(id)
	if item.get("kind") != "furniture" or item.get("slot") != FLOOR_LEFT or not available.call(id):
		return ""
	return id

static func _placement_item(value):
	return value.get("item") if value is Dictionary else value

static func allocated(data: Dictionary, id: String, except := "") -> int:
	var used := 0
	for key in data.placed:
		if key != except and _placement_item(data.placed[key]) == id:
			used += 1
	return used

static func visible_room(data: Dictionary, lookup: Callable, available: Callable) -> Dictionary:
	var shown := {}
	var used := {}
	var keys: Array = data.placed.keys().filter(func(key): return key is String)
	keys.sort()
	for key in keys:
		if not key is String or (key != FLOOR_LEFT and not key.begins_with("room-")):
			continue
		var value = data.placed[key]
		var id = _placement_item(value)
		var anchor = value.get("anchor") if value is Dictionary else null
		if not id is String or (not value is Dictionary and key != FLOOR_LEFT):
			continue
		if (anchor == null and key != FLOOR_LEFT) or (anchor != null and not _valid_anchor(anchor)):
			continue
		var item: Dictionary = lookup.call(id)
		if item.get("kind") != "furniture" or item.get("slot") != FLOOR_LEFT or not available.call(id):
			continue
		if int(used.get(id, 0)) < count(data, id):
			shown[key] = {"item": id, "anchor": anchor}
			used[id] = int(used.get(id, 0)) + 1
	return shown

static func move_or_add(data: Dictionary, key: String, id: String, anchor: Vector2, lookup: Callable, available: Callable) -> Result:
	if not _valid_anchor([anchor.x, anchor.y]):
		return Result.BAD_DATA
	if data.placed.has(key) and visible_room(data, lookup, available).get(key, {}).get("item") != id:
		return Result.BAD_DATA
	var result := _furniture_result(data, id, lookup, available)
	if result != Result.OK:
		return result
	if allocated(data, id, key) >= count(data, id):
		return Result.BAD_COUNT
	data.placed[key] = {"item": id, "anchor": [anchor.x, anchor.y]}
	return Result.OK

static func _valid_anchor(anchor) -> bool:
	return anchor is Array and anchor.size() == 2 and anchor.all(
		func(value): return (value is float or value is int) and is_finite(value) and value >= 0 and value <= 1)

## What to show: slot -> item id, for equipped items that are known, owned, still in that slot and
## available in this build. Everything else stays in the data, unshown.
static func visible_equipment(data: Dictionary, lookup: Callable, available: Callable) -> Dictionary:
	var shown := {}
	for slot in data.equipped:
		var id = data.equipped[slot]
		if typeof(id) != TYPE_STRING:
			continue
		var item: Dictionary = lookup.call(id)
		if not item.is_empty() and item.kind == "wearable" and item.slot == slot and count(data, id) > 0 and available.call(id):
			shown[slot] = id
	return shown

static func _is_count(value) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) and value == floorf(value) and value >= 1 and value <= MAX_COUNT
