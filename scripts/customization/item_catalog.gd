extends RefCounted
## Item definitions (plans/customization.md, C2): stable item ids with a kind, a slot name and an
## asset_id, read from assets/customization/items.json. Data only: it does not know how assets look
## or fit (asset_catalog.gd and slots.json) or who owns what (inventory.gd).

const DEFAULT_PATH := "res://assets/customization/items.json"
const KINDS := ["wearable"] # "furniture" arrives with C4.

var items: Dictionary = {} # id -> {kind, slot, asset_id, tags}
var problems: Array[String] = [] # Entries that were skipped, for tests and diagnostics.

static var _default = null

## The game's catalog, read once.
static func shared():
	if _default == null:
		_default = from_file(DEFAULT_PATH)
	return _default

static func from_file(path: String):
	var catalog = new()
	var json := JSON.new()
	if not FileAccess.file_exists(path):
		catalog.problems.append("missing " + path)
	elif json.parse(FileAccess.get_file_as_string(path)) != OK:
		catalog.problems.append("invalid JSON in %s at line %d" % [path, json.get_error_line()])
	else:
		catalog.read(json.data)
	return catalog

static func from_data(data):
	var catalog = new()
	catalog.read(data)
	return catalog

static func is_valid_id(id) -> bool:
	if typeof(id) != TYPE_STRING or id.is_empty() or id.length() > 63 or id.begins_with("-") or id.ends_with("-"):
		return false
	for character in id:
		if not (character >= "a" and character <= "z") and not (character >= "0" and character <= "9") and character != "-":
			return false
	return true

func read(data) -> void:
	if typeof(data) != TYPE_DICTIONARY or data.get("version") != 1.0 or typeof(data.get("items")) != TYPE_DICTIONARY:
		problems.append("catalog must be {version: 1, items: {...}}")
		return
	for id in data.items:
		var entry = data.items[id]
		var problem := _check(id, entry)
		if problem != "":
			problems.append("%s: %s" % [id, problem])
			continue
		items[id] = {"kind": entry.kind, "slot": entry.slot, "asset_id": entry.asset_id,
			"tags": entry.get("tags", []).duplicate(), "name": entry.get("name", "")}

func _check(id, entry) -> String:
	if not is_valid_id(id): return "id must be lowercase letters, digits and hyphens"
	if typeof(entry) != TYPE_DICTIONARY: return "not an object"
	if entry.get("kind") not in KINDS: return "kind must be one of " + ", ".join(KINDS)
	if typeof(entry.get("slot")) != TYPE_STRING or entry.slot.is_empty(): return "slot must be text"
	if typeof(entry.get("asset_id")) != TYPE_STRING or entry.asset_id.is_empty(): return "asset_id must be text"
	var tags = entry.get("tags", [])
	if typeof(tags) != TYPE_ARRAY or not tags.all(func(tag): return typeof(tag) == TYPE_STRING): return "tags must be a list of text"
	if typeof(entry.get("name", "")) != TYPE_STRING: return "name must be text"
	return ""

## Display text: the item's name, or its id with hyphens as spaces, capitalized ("" if unknown).
func display_name(id: String) -> String:
	if not items.has(id):
		return ""
	return items[id].name if items[id].name != "" else id.replace("-", " ").capitalize()

## The definition of an item, or an empty dictionary if this catalog does not know it.
func item(id: String) -> Dictionary:
	return items.get(id, {}).duplicate(true)
