# Furniture arrangement developer playtest

The owner approved the three room rearrangement phases. Use the isolated combined spatial playtest with the existing stock stool and temporary bed.

## Playtest

Run `pwsh -File tests/playtest.ps1 -Feature combined -Spatial -Orientation portrait` from the checkout. Use `landscape` for the other orientation. Open **Furniture → Arrange**. Choose **+ Test bed** or **+ Stock stool**, then drag into the room and release over a valid area. Drag an existing item to move it, or select it and choose **Remove selected**. **Done** resumes the game. Escape cancels a pending placement or closes Arrange. A window resize cancels the current drag and reprojects the saved layout.

The translucent preview turns green for a valid drop and red for a blocked one. Arrange pauses gameplay input and the movement clock, so mouse or touch editing cannot poke the blob. An invalid drop or refused save keeps the committed layout. WASD, Q/E, F, P, and N are still available after leaving Arrange in the isolated developer playtest.

## Manual review corrections

The room backdrop is temporary geometry in the spatial playtest. A low-contrast wall meets a shaded floor at the configured back edge. The floor rectangle uses the same projected canvas as X/Z movement, perspective scale and footprints. In Arrange, the green outline shows the usable floor after HUD insets. Any floor anchor is eligible if its whole footprint fits that area and its art clears the HUD, reserved window and viewport edge. A silhouette can rise in front of the wall while its footprint remains on the floor. The wall has no placement surface for the current furniture.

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
