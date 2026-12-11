# Close view stays still during autonomous movement

**Status:** Requested by the owner on December 11, 2026: "The player's selected perspective should remain stationary during autonomous movement." Merged on December 11, 2026 in PR #111 (merge `65c2bef`) after independent review. It supersedes one rule of the approved [contact and camera framing](contact-camera.md) (item 3, "moves only if the blob would otherwise leave the frame") for the blob's own movement.

## Player-visible behavior

After the player picks a Closer step, the view holds exactly where that step framed it while the blob wanders, walks to furniture, does an activity (including zoomies), backs away after a refusal, or walks to bed. If the blob walks out of the close view, the view does not follow. **Farther** brings the whole room back. The view still reframes when the player changes the step or resizes the window, and when an activity offer opens or closes. It still follows the blob to keep it framed while the player's own action moves it: a poke reaction, or an approach or contact phase.

## Current behavior and cause

[`Relationship._update_view`](../scripts/relationship.gd) frames a step once, when the step, window size or offer reserve changes. On every other frame it still runs `held_extra = minf(held_extra, fit)` and `held_shift = _framed_shift(...)`, which nudges the view whenever the drawn blob (`actor.global_transform`, including the walking hop, lean and squash) reaches past the frame. [`SpatialMovement.view_step`](../scripts/spatial_movement.gd) keeps wandering feet inside the held view using a fixed FRAME box, so near an edge the drawn pose can exceed it by a fraction of a pixel. The view then creeps after the blob by about 0.2–0.4 px a frame. `tests/relationship.gd` first-minutes caught this intermittently: 6 of 72 runs on `34d5aea`, and 2 of 72 on `22270c8`, before the room activities. Furniture routes and activity approaches are not clamped to the view at all, so they could pan it further.

## Pseudocode

```text
on a step change, a resize, or an offer opening or closing:
    frame the held view as before (low, FRAME else BODY)
each other frame:
    if the player's action is moving the blob
            (a poke reaction is playing, or the phase is an approach/contact phase and not the refusal retreat)
        and the blob is not walking and no room activity is running:
        nudge the held view to keep FRAME (else BODY) in the area; the zoom may only shrink
    else:
        keep the held view exactly as it is
```

## Edge cases

- A blob that walks out of the close view stays out of it until the player presses Farther, changes the step, or pokes. No catch-up pan happens when the walk ends.
- `view_step` still keeps ordinary wandering inside the held view, so the blob usually stays in sight.
- A poke reaction near the edge still keeps the blob framed, as before.
- At the closest step, walking toward the front can make the blob larger than the frame; the zoom no longer shrinks for that.
- An offer opening or closing still reframes once (the one event-driven change approved in #106).

## Acceptance

- In first-minutes, the held view never moves while the blob walks (to any target) or an activity runs: 0 pans across repeated runs, where `main` failed about 1 run in 12.
- A blob placed outside the held view, as a walk could leave it, does not pan the view; a poke reaction there still reframes it.
- The relationship visit, return and first-minutes scenarios, and the room activity checks, still pass on both renderers.
