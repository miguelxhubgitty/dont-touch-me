extends RefCounted
## Cosmetic attachments (plans/customization.md, step C1). Presentation only: attachments never
## change timing, hit tests or audio. Created by the blob only when something is equipped, so an
## unequipped blob renders exactly as before.
##
## Anchors are in body-local coordinates shared by both renderers (eyes sit at y = -113):
## - authored renderer: one Sprite2D per slot under the AnimationPlayer's Breathing node, so it
##   inherits every squash, stretch, tilt and reaction transform automatically;
## - procedural fallback: drawn inside the blob's own _draw with the body transform, behind the
##   body for "back" and in front of the face (but behind the sign and box) for the others.

const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const SLOTS := ["head", "face", "neck", "back"]
## Fixed anchors; "head" is replaced by the top of the actual outline. Face/neck/back are
## provisional until their first items are reviewed.
const ANCHORS := {"head": Vector2(0, -192), "face": Vector2(0, -113), "neck": Vector2(0, -36), "back": Vector2(0, -90)}
const BEHIND_BODY := ["back"]

var actor
var equipped: Dictionary = {} # slot -> {asset_id, texture, pivot, sprite}

func _init(owner) -> void:
	actor = owner

func equip(slot: String, asset_id: String) -> bool:
	if slot not in SLOTS:
		return false
	var asset := AssetCatalog.resolve(asset_id)
	if asset.is_empty():
		return false
	unequip(slot)
	var item := {"asset_id": asset_id, "texture": asset.texture, "pivot": asset.pivot, "sprite": null}
	var breathing = actor.get("breathing")
	if breathing != null:
		var sprite := Sprite2D.new()
		sprite.name = "Attachment_" + slot
		sprite.texture = asset.texture
		sprite.centered = false
		sprite.position = anchor(slot) - asset.pivot
		breathing.add_child(sprite)
		if slot in BEHIND_BODY:
			breathing.move_child(sprite, 0)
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

func anchor(slot: String) -> Vector2:
	if slot == "head":
		return Vector2(0, outline_top())
	return ANCHORS[slot]

## Top of the body outline in body-local coordinates for the renderer currently shown.
func outline_top() -> float:
	var outline: PackedVector2Array = actor.idle_outline if actor.has_method("uses_authored_visual") and actor.uses_authored_visual() and not actor.idle_outline.is_empty() else actor._silhouette()
	var top := INF
	for point in outline:
		top = minf(top, point.y)
	return top

## Reaction rules (approved for the prototype, subject to visual review). Returns 0..1 opacity.
func opacity() -> float:
	if actor.box_amount > 0.0: # inside or behind the box
		return 0.0
	if actor.spike_extension > 0.0: # Puffer-huff spikes out
		return 0.0
	return clampf(1.0 - actor.turn_amount, 0.0, 1.0) if actor.turn_amount < 0.97 else 0.0

## Called after every pose update: keeps authored sprites at their anchors and applies the rules.
func sync() -> void:
	var alpha := opacity()
	for slot in equipped:
		var sprite = equipped[slot].sprite
		if sprite != null:
			sprite.position = anchor(slot) - equipped[slot].pivot
			sprite.visible = alpha > 0.0
			sprite.modulate.a = alpha

## Fallback renderer: called from the blob's _draw while the body transform is active.
func draw_fallback(canvas: CanvasItem, behind_body: bool) -> void:
	var alpha := opacity()
	if alpha <= 0.0:
		return
	for slot in equipped:
		if (slot in BEHIND_BODY) == behind_body:
			canvas.draw_texture(equipped[slot].texture, anchor(slot) - equipped[slot].pivot, Color(1, 1, 1, alpha))
