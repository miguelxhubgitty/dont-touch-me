extends RefCounted
## Cosmetic attachments (plans/customization.md, step C1). Presentation only: attachments never
## change timing, hit tests or audio. Created by the blob only when something is equipped, so an
## unequipped blob renders exactly as before.
##
## Positions come from data: slots.json gives each slot's body-local anchor, and each asset's fit
## (asset_map.json) gives its offset, scale, rotation, pivot and mode:
## - "deform": follows the body's squash, stretch and tilt;
## - "rigid" (default): sits on the deformed anchor point and follows tilt, but keeps its own scale.
## Authored renderer: a Sprite2D per slot, under the AnimationPlayer's Breathing node (deform) or
## beside it (rigid). Procedural fallback: drawn inside the blob's own _draw, behind the body for
## behind_body slots and between the face and the sign/box for the others.

const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")

var actor
var equipped: Dictionary = {} # slot -> {asset_id, texture, pivot, fit, behind, sprite}

func _init(owner) -> void:
	actor = owner

func equip(slot: String, asset_id: String) -> bool:
	var slot_data := AssetCatalog.slot(slot)
	var asset := AssetCatalog.resolve(asset_id)
	if slot_data.is_empty() or asset.is_empty() or asset.fit.slot not in ["", slot]:
		return false
	unequip(slot)
	var item := {"asset_id": asset_id, "texture": asset.texture, "pivot": asset.pivot, "fit": asset.fit,
		"behind": slot_data.behind_body, "anchor": slot_data.anchor, "sprite": null}
	var breathing = actor.get("breathing")
	if breathing != null:
		var sprite := Sprite2D.new()
		sprite.name = "Attachment_" + slot
		sprite.texture = asset.texture
		sprite.centered = false
		sprite.offset = -asset.pivot
		var parent: Node = breathing if asset.fit.mode == "deform" else breathing.get_parent()
		parent.add_child(sprite)
		if item.behind:
			parent.move_child(sprite, 0 if parent == breathing else breathing.get_index())
		item.sprite = sprite
	equipped[slot] = item
	sync()
	actor.queue_redraw()
	return true

func unequip(slot: String) -> void:
	if not equipped.has(slot):
		return
	var sprite = equipped[slot].sprite
	if sprite != null:
		sprite.get_parent().remove_child(sprite)
		sprite.queue_free()
	equipped.erase(slot)
	actor.queue_redraw()

## Body-local anchor point of a slot for the renderer currently shown.
func anchor(slot: String) -> Vector2:
	var spec = equipped[slot].anchor if equipped.has(slot) else AssetCatalog.slot(slot).get("anchor")
	return Vector2(0, outline_top()) if spec is String else spec

## Top of the body outline in body-local coordinates.
func outline_top() -> float:
	var outline: PackedVector2Array = actor.idle_outline if actor.has_method("uses_authored_visual") and actor.uses_authored_visual() and not actor.idle_outline.is_empty() else actor._silhouette()
	var top := INF
	for point in outline:
		top = minf(top, point.y)
	return top

## Placement of an item relative to a body transform (body-local -> parent space).
## The texture is then drawn at -pivot, so pivot, offset, scale and rotation all apply around the pivot.
func placement(slot: String, body: Transform2D) -> Transform2D:
	var item: Dictionary = equipped[slot]
	var fit: Dictionary = item.fit
	var local := Transform2D(fit.rotation, fit.scale, 0.0, anchor(slot) + fit.offset)
	if fit.mode == "deform":
		return body * local
	var tilt := body.get_rotation()
	return Transform2D(tilt + fit.rotation, fit.scale, 0.0, body * anchor(slot) + fit.offset.rotated(tilt))

## Reaction rules (approved for the prototype, subject to visual review). Returns 0..1 opacity.
func opacity() -> float:
	if actor.box_amount > 0.0: # inside or behind the box
		return 0.0
	if actor.spike_extension > 0.0: # Puffer-huff spikes out
		return 0.0
	return clampf(1.0 - actor.turn_amount, 0.0, 1.0) if actor.turn_amount < 0.97 else 0.0

## Called after every authored pose update: places the sprites and applies the rules.
func sync() -> void:
	var alpha := opacity()
	for slot in equipped:
		var sprite = equipped[slot].sprite
		if sprite == null:
			continue
		# Deform sprites live in Breathing space; rigid ones beside it, placed from its transform.
		sprite.transform = placement(slot, Transform2D.IDENTITY) if sprite.get_parent() == actor.breathing else placement(slot, actor.breathing.transform)
		sprite.visible = alpha > 0.0
		sprite.modulate.a = alpha

## Fallback renderer: called from the blob's _draw while the body transform is active.
func draw_fallback(canvas: CanvasItem, behind_body: bool) -> void:
	var alpha := opacity()
	if alpha <= 0.0:
		return
	var body := fallback_body()
	for slot in equipped:
		if equipped[slot].behind == behind_body:
			canvas.draw_set_transform_matrix(placement(slot, body))
			canvas.draw_texture(equipped[slot].texture, -equipped[slot].pivot, Color(1, 1, 1, alpha))
	canvas.draw_set_transform_matrix(body)

## Highest drawn point, in the actor's space, of the body and anything worn on it.
func visual_top() -> float:
	var body := fallback_body()
	var top := (body * Vector2(0.0, outline_top())).y
	for slot in equipped:
		var item: Dictionary = equipped[slot]
		var texture: Texture2D = item.texture
		if texture == null:
			continue
		var art := Rect2(-item.pivot, texture.get_size())
		var place := placement(slot, body)
		for corner: Vector2 in [art.position, Vector2(art.end.x, art.position.y), art.end, Vector2(art.position.x, art.end.y)]:
			top = minf(top, (place * corner).y)
	return top

func fallback_body() -> Transform2D:
	return Transform2D(actor.body_angle, actor._fallback_body_scale(), 0.0, actor.body_position)
