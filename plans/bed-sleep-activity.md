# Stock bed sleep activity

Owner approved the single-slot developer trial, the 3.6-second maximum sleep approach, and the elevated wake handoff. The implementation uses a temporary non-shippable bed in the existing isolated spatial playtest.

## Room navigation revision

Furniture declares a logical X/Z footprint and named pairs of approach and entry anchors. Use a small `AStarGrid2D` with solid footprint cells and diagonals that cannot cut corners. Keep straight travel where the segment is clear. Compare the lengths of completed routes to choose an approach, then use the paired entry hop. The 3.6-second sleep budget includes the routed walk and entry. Walking stops if no safe route exists.

Wandering and explicit approaches share the same route planner and walker. All ordinary walking, including developer WASD, sweeps against the same footprints and clearance. A blocked diagonal can slide along one safe axis. If a placement change or existing reaction leaves the blob overlapping a footprint, walking can retreat through the nearest edge. Compare bounds and placement geometry to invalidate routes on placement, removal, movement, or resize. The designated entry hop, existing reactions, hit testing, and draw order stay independent of walking collision. Press N in the isolated spatial playtest for the footprint, route, and anchor overlay.

## Playtest

Run `pwsh -File tests/playtest.ps1 -Feature combined -Spatial -Orientation portrait` from the checkout. Use `landscape` for the other orientation. Open Furniture, choose Test bed, close the menu, and wait for the normal sleep window. The blob walks to the bed and hops to the mattress. Poke it to see its usual wake reaction and return to the floor. Replace the bed with the stool or empty placement to see ordinary floor sleep.

## Implementation

The [blob scheduler](../scripts/blob.gd) still decides when sleep starts and dispatches the original audio and reactions. It allows [the furniture activity](../scripts/customization/furniture_activity.gd) one bounded attempt when sleep is due. The activity uses the shared spatial walk, interpolates the entry hop between configured floor and mattress anchors, then hands sleep back to the original scheduler. The room [resolves mattress contact](../scripts/customization/room_furniture.gd) using the actual sprite scale, so the same fixture works in both orientations and perspective modes.

Accepted pokes keep the original scoring and reaction locks. During entry or sleep, the activity releases the bed and gradually removes the mattress offset while the existing reaction runs. The same exit also handles a bed removed under a sleeping blob. Sleep location and progress are transient. Only the placed furniture ID persists through the existing single-slot save.

```text
original sleep decision → eligible bed and reachable approach?
    yes → shared walk → bounded entry hop → existing sleep
    no → existing floor sleep
accepted poke or removed target → clear pending entry → settle from current elevation
```

The Windows bed tests check both renderers and orientations with perspective on and off, continuous entry and exit, routed wake input, awake poke interruptions, in-place fallback, and the attempt deadline. A separate restart scenario checks the bed and stool sharing the existing saved slot.
