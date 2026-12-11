extends RefCounted
## Test-only save teardown. Suites in one run share a test profile, and the
## SaveStore autoload writes user://save.json for them. Without this, a later
## suite starts with their hat, stool or bed already in place.

## Call just before quitting. Stops further saves (including the one on exit)
## and deletes the save files this suite left behind.
static func discard(tree: SceneTree) -> void:
	var store := tree.root.get_node_or_null("SaveStore")
	if store == null:
		return
	var path: String = store.save_path
	store.close_profile()
	for suffix in ["", ".previous", ".tmp", ".lock"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
