# 2.5D room movement

Status: owner approved phases 1–3 on December 8, 2026. Implemented for isolated developer review. Baseline is the Yawn shading integration, `8c813de`.

## Owner review revision

In the isolated spatial playtest, all three movement sources play the same distance-driven walk. The blob makes small hops with a soft landing squash, yields to a normal reaction when poked, and resumes the existing idle scheduler at rest. Perspective starts enabled. The far and near scale limits remain room data, with original size at the legacy ground row.

During an undisturbed awake interval, the blob waits roughly six to nine seconds before choosing a room lookout. It walks there, pauses to look, and may make one more short leg before resting. Room waypoints keep trips within bounds and away from short jittering steps. The existing sleep deadline takes precedence. Manual input and furniture approaches take over immediately. An accepted poke cancels the bout and uses the existing reaction path. Wandering and controls stay in the isolated spatial playtest.

```text
reaction or sleep → stop walking
manual or furniture request → cancel wandering and use shared mover
uninterrupted wait → walk to room lookout → observe → optional second lookout → rest
actual ground travel → advance stride and suppress idle clips
no travel → settle the hop and resume idle
```

[The existing controller](../scripts/blob.gd) owns reaction movement, animation timing, touch outcomes and audio. Its JUMP, RECOIL and WAKE lift are sampled separately from the local pose. [The spatial playtest](../scripts/spatial_movement.gd) adapts the controller's X at the current Z and composes test elevation and optional perspective around the ground row. Existing reactions retain their locks and horizontal travel at the current depth. Renderers and hit tests use the same projected actor transform. The HUD and title are outside room painter order.

[Room data](../assets/customization/room_layout.json) sets the walkable depth rows and perspective scale limits. The stock stool keeps its C4 placement and art pivot. Its approach is a separate logical X/Z offset. The room compares projected ground rows, using the item order at a tie. The shared mover accepts any reachable current placement anchor, and stops on arrival, removal or an accepted poke. SaveStore still owns furniture and wardrobe persistence. Spatial state resets on restart and resize.

```text
manual input or active furniture request → bounded X/Z travel
existing reaction → legacy trajectory at current Z
room ground → project body, shadow and furniture draw order
accepted hit → cancel approach and use the existing reaction path once
```

Run `pwsh -File tests/playtest.ps1 -Feature combined -Spatial -Orientation portrait` from the checkout. Choose `landscape` for the other orientation. Use WASD to move, Q/E to lower/lift, F to approach the stool after placing it in Furniture, and P to toggle perspective. Click the blob to poke or wake it. An accepted poke interrupts walking and settles any manual lift while the reaction plays. Add `-Fallback` for the procedural renderer or `-Orthographic` to start with perspective disabled. The launcher keeps an isolated profile separate from normal play and from the earlier combined playtest.

The fast tier includes `spatial_movement`, which checks both renderers and orientations, hit routing while lifted and scaled, painter order, approach arrival and cancellation, alternate and invalid anchors, resize, and placement and wardrobe compatibility. This phase ends at arrival. Furniture-specific animations and activities require separate design review.
