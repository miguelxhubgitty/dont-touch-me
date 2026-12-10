# Furniture arrangement developer playtest

The owner approved the three room rearrangement phases. Use the isolated combined spatial playtest with the existing stock stool and temporary bed.

## Playtest

Run `pwsh -File tests/playtest.ps1 -Feature combined -Spatial -Orientation portrait` from the checkout. Use `landscape` for the other orientation. Open **Furniture → Arrange** and choose **+ Test bed** or **+ Stock stool**. A furniture tile in the main menu also opens Arrange. With an item selected, start the drag on the floor and release over a valid area. Drag an existing piece to move it, or select it and choose **Remove selected**. **Done** resumes the game. Escape cancels a pending placement or closes Arrange. A window resize cancels the current drag and reprojects the saved layout.

The translucent preview turns green for a valid drop and red for a blocked one. Arrange pauses gameplay input and the movement clock, so mouse or touch editing cannot poke the blob. An invalid drop or refused save keeps the committed layout. WASD, Q/E, F, P, and N are still available after leaving Arrange in the isolated developer playtest.

When the viewport changes during bed sleep, reproject the furniture, resolve the same bed and
approach by ID, then update the landing and mattress support before drawing. Keep the sleep
clock and one-time cue. If that placement or landing is no longer valid, use a clear floor
position. A furniture edit still uses the approved startled exit.

## Manual review corrections

The final perspective review uses a configurable 0.72–1.32 depth scale with unit scale at the existing baseline. The blob and its accessories, a placed or dragged furniture sprite, and projected mattress contact all use the shared depth scale. Floor furniture keeps a fixed reference size relative to the blob in both orientations. Ground approaches and collision footprints keep their logical room coordinates. Screen-edge and HUD fit checks still apply to the scaled sprite.

The room backdrop is temporary geometry in the spatial playtest. A low-contrast wall meets the shaded floor at the configured back edge. The visible floor, navigation bounds and green Arrange guide share the same rectangle after HUD insets. Furniture footprints can touch the back wall. Floor silhouettes may pass in front of the reserved window area while their footprints stay on the floor. Only catalog entries explicitly configured for the wall can use it; wall objects draw behind the blob and floor furniture and contribute no navigation footprint.

Dropping a piece over the standing blob moves it to the nearest clear ground point after the save accepts. The drop still has to clear other furniture. An occupied bed retains its approved startled wake and previous safe landing; the editor rejects a drop that would block that landing. Bed approach and entry anchors use the placement's current position at any depth.

Both the projected furniture art and the full ground footprint must fit inside one placement band, clear of the screen edges, HUD and reserved window. Preview validation checks the supported orientations and the larger of perspective and orthographic art sizes. Previously saved placements that fail the stricter bounds stay in the save and can be recovered as red pieces in Arrange.

Moving or removing an occupied bed wakes the blob at the commit. The eyes open immediately and the existing hop and squash components form a short startle. Only that animation advances while Arrange is open. It settles at the previous floor landing, without following the changed placement or registering a poke. Finishing Arrange lets normal autonomous behavior resume.

## Implementation

The existing SaveStore customization section is version 2. A known version-1 floor-left placement becomes a stable placement record at its authored location. Other old data remains intact. An edited placement stores its item ID and normalized room anchor. Only owned units can be placed. Placement IDs are stable across moves and relaunches.

```text
pointer → tentative room anchor → project and validate without moving the committed scene
valid drop → existing SaveStore write gate → publish layout → update all footprints and anchors
continue simulation → replan active approach to the same placement, or release safely
```

Each piece uses the existing perspective scale, floor footprint and interaction offsets. Its ground row determines rendering order. The room publishes all committed footprints to the existing navigation grid. An approach replans within its original activity budget. If a bed moves during entry or sleep, the existing smooth exit uses the previous safe landing position. A drop that would block the blob's ground or landing point is invalid.

Hitbox tuning, floor perspective and alignment, and final artwork and proportions remain in the deferred visual pass.
