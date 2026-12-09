extends RefCounted
## Resolves visual asset_ids through assets/customization/asset_map.json (the two-track
## contract from the adobe-production skill), and attachment slots through slots.json.
## Gameplay code only ever names an asset_id and a slot; positions live in these files, so art
## and fit can be adjusted without code changes.

const MAP_PATH := "res://assets/customization/asset_map.json"
const SLOTS_PATH := "res://assets/customization/slots.json"
const MODES := ["rigid", "deform"]
static var _assets: Dictionary = {}
static var _slots: Dictionary = {}
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_assets = _read(MAP_PATH, "assets")
	_slots = _read(SLOTS_PATH, "slots")

static func _read(path: String, key: String) -> Dictionary:
	var json := JSON.new()
	if FileAccess.file_exists(path) and json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
		var value = json.data.get(key)
		if value is Dictionary:
			return value
	return {}

## {anchor: Vector2 or "outline_top", behind_body: bool}, or empty if the slot is unknown.
static func slot(name: String) -> Dictionary:
	_load()
	var entry = _slots.get(name)
	if not entry is Dictionary:
		return {}
	var anchor = entry.get("anchor")
	if anchor is Array and anchor.size() == 2:
		anchor = Vector2(anchor[0], anchor[1])
	elif anchor != "outline_top":
		return {}
	return {"anchor": anchor, "behind_body": entry.get("behind_body") == true}

static func slots() -> Array:
	_load()
	return _slots.keys()

## Returns {texture, pivot, shippable, fit} or an empty dictionary if the asset cannot be used.
## fit = {slot, mode, offset, scale, rotation}; missing fields take neutral defaults (rigid).
## Non-shippable (placeholder or unapproved) assets are refused outside debug builds.
static func resolve(asset_id: String) -> Dictionary:
	_load()
	var entry = _assets.get(asset_id)
	if not entry is Dictionary or not entry.get("active_path") is String:
		return {}
	var shippable: bool = entry.get("shippable") == true
	if not shippable and not OS.is_debug_build():
		return {}
	var path := "res://" + str(entry.active_path)
	if not ResourceLoader.exists(path):
		return {}
	var texture = load(path)
	var pivot = _vector(entry.get("pivot"), Vector2.INF)
	if not texture is Texture2D or pivot == Vector2.INF:
		return {}
	var raw_fit = entry.get("fit", {})
	if not raw_fit is Dictionary:
		return {}
	var fit := {
		"slot": str(raw_fit.get("slot", "")),
		"mode": str(raw_fit.get("mode", "rigid")),
		"offset": _vector(raw_fit.get("offset", [0, 0]), Vector2.INF),
		"scale": _vector(raw_fit.get("scale", [1, 1]), Vector2.INF),
		"rotation": deg_to_rad(float(raw_fit.get("rotation_degrees", 0.0))),
	}
	if fit.mode not in MODES or fit.offset == Vector2.INF or fit.scale == Vector2.INF or fit.scale.x == 0 or fit.scale.y == 0:
		return {}
	return {"texture": texture, "pivot": pivot, "shippable": shippable, "fit": fit}

static func _vector(value, fallback: Vector2) -> Vector2:
	if value is Array and value.size() == 2 and typeof(value[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(value[1]) in [TYPE_INT, TYPE_FLOAT]:
		return Vector2(value[0], value[1])
	return fallback
