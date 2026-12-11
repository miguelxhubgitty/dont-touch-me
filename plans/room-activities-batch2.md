# Autonomous room activities, batch 2: tea, eating and knitting

**Status:** Design approved by the owner on December 11, 2026 (all six decisions below). Implemented on `claude/room-activities-batch2` (draft PR #108), verified as listed under *Implementation*, awaiting review. It builds on batch 1 ([room-activities.md](room-activities.md), draft PR #107), which must merge first. Toys, M4 and general animation transitions stay paused.

## What the player sees

Each activity is a short routine of 7–9 s at a placed piece of furniture. Each has its own silhouette, rhythm and a prop that visibly changes the room.

- **Tea break (side table).** A cup and saucer sit on the side table, with a thin wisp of steam. The blob walks over, leans in and lifts the cup in front of itself. Then:
  - It **blows** twice: its cheeks puff, the body squashes a little and the steam bends away.
  - It **sips** twice: it tips back slightly, its eyes close and the cup tilts.
  - It ends with a **contented sigh**: the body sags and widens, the eyes curve, and one small puff of steam rises.
  - It sets the cup back. The steam on the table is a little thinner for a few seconds, then recovers.
- **A little snack (woven mat).** A small plate with a round biscuit sits at one corner of the mat. The blob sits down on the mat with a soft squash and takes **three bites**:
  - Each bite is a quick lean with a squash-and-stretch chomp, and a bite-shaped notch appears in the biscuit.
  - Two to four crumbs drop to the mat around it.
  - Between bites it chews with puffed, wobbling cheeks.
  - After the last bite there is a happy side-to-side wiggle with curved eyes.
  - The crumbs stay on the mat for about 4.5 s, then fade. The plate is whole again once the blob leaves, so there is no feeding or depletion.
- **Knitting (stool).** A yarn ball with two needles rests on the floor at the foot of the stool. The book keeps the seat. The blob settles beside the stool and picks up the needles; a strand of yarn now runs from the ball to its work. Then:
  - It knits in a steady rhythm: a small sway and a needle tick every 0.45 s. A small swatch below the needles grows by three rows.
  - Halfway through, the ball rolls a short way across the floor as yarn pulls off it. The blob's eyes follow it, it pauses for a beat, then it goes back to knitting.
  - At the end it lowers the work. The ball rolls back to the stool and the swatch is gone, so nothing is kept.
- **Handbook.** Three new entries are recorded the first time the player sees each one finish: "Tea Break", "A Little Snack" and "Knit One". Before that, each shows a hint (for example "Put a side table in the room and wait quietly."). No entry grants an item.

Watching is enough. A poke, an approach, an offer, a menu, Arrange, drowsiness or sleep always takes priority, exactly as in batch 1.

## Current behavior (source)

- [`RoomActivities`](../scripts/room_activities.gd), owned by `SpatialMovement`, runs one activity at a time:
  - `try_start` chooses READ (weight 2) or ZOOM (weight 1).
  - `step` moves the blob along a phase machine.
  - `apply_pose` adds a pose layer that both renderers read.
  - `interrupt` ends the activity at once with no record.
  - `_scheduled_soon` waits 13.5 s (`SCHEDULE_LEAD`) before an offer or welcome, which is about the longest activity.
- [`RoomFurniture`](../scripts/customization/room_furniture.gd) owns the resting book:
  - The `BookRest` child is created when a piece's layout has `reading` data.
  - `reading_spots` and `reading_spot` give its stand points.
  - `set_book_held` fades it.
- [`room_layout.json`](../assets/customization/room_layout.json) gives the side table and stool their `reading` blocks. The woven mat is a `floor_covering` with a footprint. The blob can stand on it, and furniture routes treat it as open floor.
- [`Discovery.activity_finished`](../scripts/discovery.gd) records `reading` and `zoomies`. `NOTES` holds each entry's text.
- The props, steam, crumbs and speed lines are all drawn in code; there is no activity art or sound.

## Rules

- Batch 1 rules are unchanged: start conditions, companion-only starts, the shared 27–45 s pause, no immediate repeat, the 13.5 s lead before offers, interruption, and nothing starting in Arrange or a menu.
- **Eligibility:**
  - Tea needs a placed side table.
  - Eating needs a placed woven mat with a reachable seat point inside the visible band.
  - Knitting needs a placed stool whose foot-of-stool rest point and short roll path are free.
  - Reading keeps its side table or stool.
  - Two activities can share one piece, because their props rest in different places.
- **Weights:** reading 2, tea 2, eating 2, knitting 2, zoomies 1. Only eligible activities enter the draw. With more choices, each activity is rarer, so the shared pause is unchanged.
- **Length:** each activity, approach included, stays within the 13.5 s lead. If a routine would run over, its loop is cut to fit; the lead is not raised.
- **Reduced Motion:**
  - Tea and knitting are allowed; the knitting ball does not roll.
  - Eating is allowed with crumbs shown but not falling.
  - Zoomies stay excluded.

## Pseudocode

```text
RoomActivities: kind NONE | READ | ZOOM | TEA | EAT | KNIT (batch-1 fields unchanged)

try_start: options = eligible kinds except last_kind, weighted as above; pick one; start it

TEA (side table, stand points as reading):
  APPROACH -> REACH 0.63 (lean; table cup fades out, held cup fades in)
  -> BLOW 1.8 (two puffs at 0.27 and 1.08: cheeks out, squash 0.054, steam bends away)
  -> SIP 2.7 (two sips of 1.35: lean back 0.09 rad, eyes closed, cup tilts)
  -> SIGH 0.9 (scale x+0.063 y-0.054, curved eyes, one rising steam puff)
  -> RETURN 0.63 (cup back) -> done("tea"); table steam thin for 4.5 s

EAT (woven mat, seat point = mat centre offset toward the plate, inside the band):
  APPROACH -> SIT 0.45 (squash down) -> 3 x [BITE 0.36 (lean, chomp, notch, 2-4 crumbs) + CHEW 0.9 (cheek wobble)]
  -> SAVOR 1.35 (side wiggle, curved eyes) -> done("snack")
  crumbs: drawn by the mat; drop 0.27 s, rest on the mat, fade over 4.5 s; plate restored when the activity ends

KNIT (stool; ball rest at the foot of the stool, roll path checked against navigation):
  APPROACH -> PICK UP 0.63 (needles to the body; strand from ball to needles)
  -> KNIT 5.4 (tick every 0.45 s: needle angle swap, sway 0.045 rad; swatch +1 row per 1.8 s)
       at 2.7 s: ball rolls 36-54 room units over 0.9 s (unless Reduced Motion); gaze follows; 0.45 s pause
  -> PUT DOWN 0.63 (work lowered; ball rolls back over 0.45 s) -> done("knitting")

interrupt (any kind): end at once with no record; every prop snaps back to its rest; crumbs fade as normal
```

## Edge cases and acceptance

- **The piece is moved, removed or put into Arrange mid-activity.** The activity ends, and every prop is back at its rest or gone with its piece. Crumbs on a removed mat disappear with it.
- **The knitting ball's roll path is blocked** (a footprint or the edge of the view). The ball rolls only as far as is free, or not at all; knitting still runs.
- **The eating seat on the mat is outside the visible band, or not reachable.** Eating is not eligible.
- **Both renderers and both orientations.** Each new pose and prop is checked: the cup, steam, biscuit and notches, crumbs, needles, strand, swatch and ball.
- **Muted play.** Every activity must read clearly without sound.
- **Saves.** The only save changes are the new Handbook receipts.
- **Verification:**
  - Every activity: start, completion and each interruption (poke, Arrange, piece removed, menu, approach).
  - No repeats; pause and lead timing; footprint safety.
  - Handbook record and hint.
  - Seeds across both orientations, the procedural renderer, and a sound-on run.
  - Rendered previews of all three go to the owner before merge.

## Structure (part of this task; listed for approval)

- **What:**
  - Move the per-activity phase, pose and drawing code out of `room_activities.gd` into one small script per activity (`activity_read.gd`, `activity_zoom.gd`, `activity_tea.gd`, `activity_eat.gd`, `activity_knit.gd`).
  - Keep the shared controller (scheduling, choice, interrupt, pause, the lead) in `room_activities.gd`.
  - Replace `RoomFurniture`'s single `BookRest` with a list of named rest props per piece, read from a `rests` block in the layout. `reading` becomes one entry in that list.
- **Why:** With five activities in one file, `room_activities.gd` would grow to well over 1,000 lines, and every phase `match` would mix unrelated routines.
- **Impact:** Reading and zoomies behave exactly as now.
- **Risk:** The batch 1 timing and seed checks could regress. Mitigation: move reading and zoomies first with no behavior change, prove it with the full batch-1 scenario in every mode and seed sample, and only then add the new activities.
- **Priority:** Do it before the new activities, in the same PR.

## Decisions for the owner

1. **Props and furniture:**
   - The cup on the side table.
   - The biscuit plate on the woven mat.
   - The yarn ball at the foot of the stool.
2. **Art:** draw all three props in code for review, as the book was. A reviewed stock-first art set can replace them later.
3. **Sound:** none in this batch, so it must read in muted play. Short cues (a sip, a crunch, a needle tick) would need approved audio assets as a follow-up.
4. **Handbook titles:** "Tea Break", "A Little Snack" and "Knit One".
5. **Weights:** reading, tea, eating and knitting at 2 each, zoomies at 1.
6. **The structure change above.**

## Implementation (December 11, 2026)

**Structure.** [`room_activities.gd`](../scripts/room_activities.gd) is now the shared controller: scheduling, the weighted choice, the furniture approach, interruption, the pause and the 13.5 s lead. Each routine is a small script in [`scripts/activities/`](../scripts/activities/), extending [`activity.gd`](../scripts/activities/activity.gd): `read.gd` and `zoom.gd` (moved verbatim), plus `tea.gd`, `snack.gd` and `knit.gd`. [`RoomFurniture`](../scripts/customization/room_furniture.gd) replaces `BookRest` with named `RestProp`s read from a `rests` block in [`room_layout.json`](../assets/customization/room_layout.json); `activity_spots(prop)` and `activity_spot(...)` replace the reading-only lookups. `SpatialMovement` calls `update_rests` instead of `set_book_held`, and `advance_effects` each frame for effects that outlast a routine (steam recovery, crumbs, the biscuit fading back).

**Preserving batch 1.** The restructure was checked before any new routine existed (the three were placeholders that never start): the batch-1 scenario passed in all six modes, and the seed sweep (portrait seeds 1–17, landscape 1, 3, 5, 9, 12, 27) passed in all 23 runs. Reading and zoomies are offered in the same order with the same weights, so the random stream for seeded runs is unchanged.

**Differences from the proposal.** The owner approved the three player-visible ones on December 11, 2026: the file names, the side table's book moving left, and the biscuit fading back. The rest are implementation notes:

- File names are `scripts/activities/<name>.gd` rather than `activity_<name>.gd`.
- The side table's book moved left (art x 128 → 88) to leave room for the cup and saucer. Reading at the side table therefore takes its book from slightly further left.
- After a finished snack the biscuit fades back onto the plate over 1.8 s rather than appearing at once (it appears at once after an interruption).
- The knitting ball rolls 36–54 px of the stool's art (about 40–60 screen pixels in portrait), shortened in 9 px steps until its end point is on screen and outside every footprint but the stool's own.
- Falling crumbs are drawn with the blob; once landed they belong to the mat, so they move and vanish with it.
- `RoomActivities.allowed` is a test-only hook restricting which routines may start; it is empty (any) in play.
- Routines hold the controller weakly. The first version linked both ways and leaked at exit; the batch-1 run caught it.

**Verification (Godot 4.7.2, Windows):**

- Activity scenario, 0 failures in all six modes: portrait, landscape and combined flags, each on the authored and the procedural renderer. New cases: tea, snack and knitting from start to finish (phases, prop held and returned, puffs and closed-eye sips, three bites with crumbs that land and fade, the plate refilling, the ball rolling and watched, no roll under Reduced Motion, steam thin then recovered, Handbook records); and interruptions of each by a poke, the Handbook, a player approach and Arrange (tea), plus removing the mat mid-snack.
- `-Mode fast`: pass (14 Godot suites, 12 scenarios). `tests/check_discovery.py`: pass.
- Rendered previews: [docs/art-references/room-activities/](../docs/art-references/room-activities/README.md), all three activities in portrait and landscape on both renderers.
- **Preview-harness failure, found and fixed (test-only):** windowed frame-capturing runs failed about one time in five. Reading ended early and no routine could start again. A probe showed that every hold was clear except `room_visible()`, which was false because `Discovery.focused` was false. Frame capture needs a real window, and when that window lost OS focus (to another window or a parallel run), `Blob._notification` did what it should: it left the room unwatched. It also turned the actor's own `_process` back on when focus returned. The scenario now makes the capture window unfocusable, and if focus is lost anyway it restores the test's state and logs a note. Six windowed runs, three at a time, then passed with no focus loss. Headless runs never showed it, and batch 1 uses the same harness, so this was not a batch 2 regression.
- **Zoomies review fix (from #107).** #107's fixed branch is merged into this one. Because zoomies moved to `zoom.gd` here, the merge's conflict resolution carries the same change there, so #107 merging into `main` later brings nothing to redo. `zoom.gd` records zoomies only when the dash covered `MIN_LENGTH` (270 units), and `zoom_loop` plans only through lookouts reachable within a held close view. #107's `zoomies_held_view` case runs here against the routine API. The duplicated preview-focus fix from both branches was merged into one `tick` override.
- **Not verified:** sound-on play (no new sounds; muted play is the design), devices, and listening.
