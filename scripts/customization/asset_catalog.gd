extends RefCounted
## Resolves visual asset_ids through assets/customization/asset_map.json (the two-track
## contract from the adobe-production skill). Gameplay code only ever names an asset_id, so
## a placeholder can be replaced by approved art by changing the map entry and the file.

const MAP_PATH := "res://assets/customization/asset_map.json"
static var _assets: Dictionary = {}
static var _loaded := false

## Returns {texture, pivot, shippable} or an empty dictionary if the asset cannot be used.
## Non-shippable (placeholder or unapproved) assets are refused outside debug builds.
static func resolve(asset_id: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var json := JSON.new()
		if FileAccess.file_exists(MAP_PATH) and json.parse(FileAccess.get_file_as_string(MAP_PATH)) == OK and json.data is Dictionary:
			var assets = json.data.get("assets")
			_assets = assets if assets is Dictionary else {}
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
	var pivot = entry.get("pivot")
	if not texture is Texture2D or not pivot is Array or pivot.size() != 2:
		return {}
	return {"texture": texture, "pivot": Vector2(pivot[0], pivot[1]), "shippable": shippable}
