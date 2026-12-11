# Autonomous room activities: reading and zoomies

**Status:** Batch 1 (reading and zoomies) is approved by the owner, as of December 11, 2026. It comes from the private autonomous-activities proposal. Implementation is on `claude/room-activities`, and rendered previews come before any further activity. Tea, eating, knitting, toy play and the M4 backlog stay staged behind this review. General animation transitions remain paused.

## What the player sees

- **Reading.** A small closed book rests on a placed side table or stool. Every so often, during a quiet stretch, the blob walks over, leans toward the furniture and comes up holding the book open in front of itself. It reads with its eyes lowered, scanning the lines and turning a page twice. Then it closes the book, sets it back and stays put.
- **Zoomies.** Rarely, a wide-awake blob crouches with wide eyes, wiggles, and bursts into two or three fast laps of open floor with speed lines behind it. It lands with a squash, pants happily with curved eyes for a moment, and settles.
- **Handbook.** Both activities are recorded in the Handbook the first time the player sees one finish: "A Good Book" and "Zoomies". Before that, each entry shows a hint about how to see it. Neither entry grants an item.

Watching is enough; nothing asks the player to act. A poke, an approach, an offer, a menu, Arrange, drowsiness or sleep always takes priority. The book goes back to its furniture and the blob returns to its usual behavior.

## Current behavior (source)

- [`SpatialMovement.move`](../scripts/spatial_movement.gd) runs one controller per frame. In order: furniture sleep (`FurnitureActivity`), reactions and sleep, manual travel, furniture approach, relationship retreat, and then wandering. `_wander_step` waits 6.3–9 s, walks one or two lookout legs, observes, then stays in `REST` until a poke or a nap ends.
- With a companion, the blob is awake for 72–90 s at a time (`companion_timing.gd`). After its first exploration it spends most of that time in `REST`, apart from special idles.
- [`Blob._update_special_idle`](../scripts/blob.gd) schedules idles, welcomes and offers. Relationship and companion holds stop it. [`Blob._update_pose`](../scripts/blob.gd) builds the procedural pose, and [`blob_animationplayer.gd`](../scripts/blob_animationplayer.gd) reuses `body_scale`, `idle_scale_offset`, `body_angle`, `gaze` and `eye_open` for the authored renderer. `Relationship.apply_expression` is the model for an extra pose layer.
- [`Discovery.record`](../scripts/discovery.gd) commits a receipt atomically. `NOTES` hold each entry's title, hint and description.

## Rules

- An activity can start only from wander `REST` (after the normal exploration), with no special idle playing, no relationship, companion or humming hold, the room visible, the blob awake and not drowsy, and no reaction, elevation or furniture activity. Without a companion, it can start only while `idle_time` is between 3 and 9 s.
- A shared pause of 27–45 room seconds separates activities. The first chance comes 18 s after the room opens or the blob wakes. The same activity never runs twice in a row; if it is the only eligible one, that chance is skipped.
- Reading is eligible when a placed item with `reading` data has a reachable stand point within 405 room units. Zoomies are eligible when a fast loop of at least 270 units fits, and never under Reduced Motion. Weights: reading 2, zoomies 1.
- Only one activity runs at a time, and it holds special idles, welcomes and offers until it ends. Any blocking condition interrupts it: the book returns to its rest at once, and the shared pause restarts.

## Pseudocode

```text
RoomActivities (owned by SpatialMovement, one per blob)
  kind NONE | READ | ZOOM, phase, elapsed, last_kind, next_at, clock

  tick_clock(delta) while the room is visible and the blob is awake
  can_start(actor): wander == REST and the idle conditions above and clock >= next_at
  try_start(actor):
    options = []
    if last_kind != READ and reading_target(actor): options += READ x2
    if last_kind != ZOOM and not reduce_motion and zoom_loop(actor): options += ZOOM
    if options empty: next_at = clock + 9; return false
    start(pick(options))

  READ: APPROACH (walk the route at wander speed, whole floor like other furniture routes)
        -> REACH 0.63 s (lean toward the furniture, rest book fades out, held book fades in)
        -> READ 5.4 s (eyes down, line scan, page turns at 1.8 s and 3.6 s)
        -> RETURN 0.63 s (book closes and fades back to its rest) -> done(record "reading")
  ZOOM: WIND_UP 0.54 s (crouch, wide eyes, wiggle toward the first leg)
        -> DASH (2-3 lookout legs at 486/s in the visible band, stretched lean, speed lines)
        -> LAND 0.36 s (squash) -> PANT 1.8 s (curved eyes, quick breaths) -> done(record "zoomies")
  done: kind = NONE, wander stays REST, next_at = clock + rand(27, 45), last_kind = kind
  interrupt (poke, hold, sleep due, panel, Arrange, prop moved): end at once, no record, pause
```

## Edge cases and acceptance

- The reading furniture is moved, removed or put into Arrange: the activity ends, and the book is back on the furniture or gone with it.
- The route is blocked, or the stand point is too far: reading is not chosen. A route that changes during the approach is recomputed once; if it fails, the activity ends.
- Zoomies use the room's navigation, so they never enter furniture footprints, and they keep the blob's own walking band and held view.
- A poke during any phase plays the normal reaction from the blob's current position. An approach, offer or welcome waits until the activity ends.
- Both renderers show the same pose layer. The book is drawn in code in front of the body. Both orientations are covered, the activities read in muted play, and saves are unchanged apart from the two Handbook receipts.
- Verify: start, completion and each interruption; no repeats; pause timing; footprint safety; Handbook record and hint; both renderers and both orientations. Rendered previews go to the owner for review.

## Implementation and deviations

Implemented in [`room_activities.gd`](../scripts/room_activities.gd). It hooks into `SpatialMovement.move` (start, step and interrupt), `Blob._update_pose` (pose layer) and `RoomFurniture.reading_spots` (side table and stool `reading` data in `room_layout.json`). Status: in owner review on draft PR #107, not merged.

The owner approved these four deviations from the pseudocode above on December 11, 2026:

1. **Companion only.** Activities start only where a companion schedules awake and rest time, which covers the ordinary player session and the companion playtests. The no-companion rule (`idle_time` 3–9 s) was not built. Without a companion the blob has no awake window, so an activity could run into the sleep countdown.
2. **Offers and welcomes come first.** No activity starts when a duet offer or the voluntary welcome is due within 13.5 s, which is about the longest activity. Without this, the returning-blob duet offer in `player-memory` was pushed past its window.
3. **Zoom legs stay inside the walking band.** Lookouts sit 36 px inside the visible band, so the stretched dash pose never triggers the anti-clipping push. A leg that stops making progress (blocked by the view or band) or runs over its time ends early, and the next leg or the landing follows.
4. **Reading spots stay in the visible band.** The stand points are 207 px (side table) and 198 px (stool) beside the furniture centre. Only spots inside the blob's own visible band count, so the whole reading stays on screen.

## Verification

December 11, 2026, Windows, Godot 4.7.2:

- [`tests/room_activities.gd`](../tests/room_activities.gd) is added to `check_discovery.py`. It runs `player-activities` (720×1280), `player-activities-landscape` (2276×1280) and `activities` (combined developer flags, 1280×720, where the Handbook entries stay hidden). It covers: approach, reach, reading, page turns, return and book alpha; zoomies wind-up, dash speed, landing and pant; footprint and floor safety; no anti-clipping push during the dash; a poke and stool removal ending reading; opening the Handbook ending zoomies; an approach taking priority; nothing starting near sleep or before exploration ends; no immediate repeat; the shared pause; Reduced Motion; saved receipts; and the Handbook hint and description. The run passes route seeds 1–17 in portrait and a sample in landscape (`DTM_ACTIVITY_SEED`).
- `check_discovery.py` passes in full, including relationship, companion and memory scenarios. `fast`, `animation`, `audio` and the python suite all pass.
- Rendered previews (authored renderer, portrait and landscape) are in [`docs/art-references/room-activities`](../docs/art-references/room-activities/README.md).
- **Follow-up checks, after the deviations were approved:**
  - **Arrange.** Opening Arrange ends reading at once and returns the book. It also ends zoomies at once. Nothing starts while Arrange is open, and reading starts again after Done. This runs in all activity modes.
  - **Procedural renderer.** A `-procedural` suffix on any mode runs every check on the fallback renderer. `check_discovery.py` now runs `activities-procedural` on every platform. `player-activities-procedural` and `player-activities-landscape-procedural` pass on Windows. Rendered procedural previews are in the same folder: the book is held and returned, and the speed lines and dash pose draw correctly.
  - **Sound on.** `DTM_ACTIVITY_SOUND=1` unmutes the game and lists each sound with the activity phase it played in. A portrait run with the WASAPI driver exits 0, with no leaks or errors. The activities play no sounds of their own, and none of the game's sounds play during them. The poke that ends reading plays its normal reaction sound (`blink.contact`).
- Not verified: anything on a device, and how the activities sound to a person listening (the sound-on run is automated).
