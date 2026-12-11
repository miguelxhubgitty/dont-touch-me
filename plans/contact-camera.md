# Physical contact and approach camera

**Status:** Revised after the owner playtest for [draft #106](https://github.com/miguelxhubgitty/dont-touch-me/pull/106), based on the playtested content in [#105](https://github.com/miguelxhubgitty/dont-touch-me/pull/105). Existing relationship progress, consent criteria, boundaries and annoyance remain authoritative.

On the blob, a quick tap or click still pokes. After the blob explicitly welcomes contact, press and rub across its body. Contact follows the held gesture and ends on release, when the pointer leaves the body, or when the blob withdraws. A still hold stays neutral. An uninvited rub receives a refusal cue without changing annoyance. One pointer owns the gesture at a time.

The first #106 candidate tied zoom to the relationship phase, so refusal and release also pulled the camera away. The owner asked for explicit **Closer** and **Farther** controls. Closer starts the existing respectful approach and advances it once the blob is ready. Farther widens the view and honors a request for space when one is active. The chosen distance persists through refusal, release and idle. A refusal sends an awake, freely movable blob a short distance away along the room's navigation. If it cannot move safely, its refusal still stands.

Menus, observation and duet prompts keep the selected room view. Arrange temporarily uses the full floor view for placement, then resumes the selected distance. The camera choice applies to the current visit. Consent stays transient across interruptions and resizing.

### Second owner review

The previous first step changed scale by only 6.5%, repeated approaches could reuse the selected target, and the marker moved independently of the view. The three room framings now use 1.00×, 1.18× and 1.36×, and the marker is removed. Closer and Farther move one step at a time. At an end, the corresponding control is disabled. A close view keeps the room framing chosen at the time of the press, so the blob can visibly leave it on refusal. Reduced Motion applies the same explicit steps without easing or rocking.

A held rub or a deliberate drag across the body receives an immediate response. Short taps still poke. With current consent, the blob enjoys the rub with a sustained squash and curved eyes. On release, it can explicitly invite one more rub by perking up and leaning in. After that rub, or when it declines to continue, it takes space under the existing cooldown. Without current consent, or if it withdraws because it is tired or disturbed, it visibly turns away when free to do so and gives a brief refusal cue. A refusal does not turn a drag into a poke or grant trust. Resting, reactions, and protected movement retain priority.

```text
on an enabled distance press: choose the next framing and apply the existing approach or give-space rule
on each new deliberate rub: respond once using the consent valid at pointer-down and at recognition
while accepted and held: keep the petting pose in control; end on release, exit, interruption, or withdrawal
on a willing release: explicitly offer one repeat; after the repeat, start the existing break
on a denied attempt: replay the short refusal cue, preserving progress and annoyance
```

Successful rubbing should read immediately through curved, relaxed eyes and a soft squeeze. The blob rocks into the current stroke, squashes slightly and follows changes in stroke direction. Releasing or leaving the silhouette ends input and eases the expression back. Use the same pose in both renderers and preserve the original hit and reaction paths.

```text
room pointer starts on body: remember time, pointer and current permission
while held: measure deliberate motion inside the displayed body in local units
    if still eligible, long enough and stroke is sufficiently long: enter contact
on release: finish contact or dispatch a quick, still tap through existing poke logic
on interruption: cancel captured input and preserve only confirmed relationship facts
when Closer or Farther is pressed: update the camera target and existing approach or space request
on refusal: walk away along an available room path, leaving the selected camera target alone
while contact continues: follow signed strokes with a damped rock and a relaxed face
each update: ease to the player's camera target; keep the HUD fixed
```

### Independent desktop playtest fixes

In an independent Windows desktop playtest, none of six Closer attempts reached consent. After the first press, the closest view disabled Closer while the room was idle. Busy states entered a locked request for space. Several unrelated states shared one generic refusal line. The owner then set six priorities for this branch. Trust, consent, annoyance, saved facts and player control of the camera are unchanged.

1. **Reachable consent.** At the closest view, Closer still starts a new approach without zooming further. A walking, idling, humming or reacting blob explains why it can't respond yet. The approach stays in the room phase, so the player can try again at once. Sleep, drowsiness, annoyance and the post-contact break still enter the existing request for space. The first boundary tells a new player to choose Farther, which saves the existing `gave_space` fact. A scenario now follows only the on-screen lines with the scheduler running. From a fresh save, it reaches the invitation after about 15 seconds of play. The limit is two minutes.
2. **Sustained responses.** During held petting, the blob keeps a slow contented sway and a gentle squash pulse between strokes. After 3.6 seconds, the line acknowledges sustained petting. The repeat invitation keeps its perked, open-eyed pose. If the player keeps rubbing after a refusal, the turn-away and refusal line replay once the previous turn has finished. Annoyance and trust stay the same. Reduced Motion keeps the face and drops the sway.
3. **Framing.** Each step frames the blob when the player changes it, low between the top controls and the approach prompt, so it has room to step back. The view then holds still. It moves only if the blob would otherwise leave the frame, and zooms out only if the blob no longer fits. It never zooms back in until the player changes the step. The frame is sized for a full Stretch and a worn hat. *This still changes the earlier rule that the framing never moves while the blob moves: the view stays fixed whenever the blob stays in frame.* **Superseded for the blob's own movement on December 11, 2026:** the view no longer follows walking, activities or the refusal retreat, only player-caused motion. See [close-view-stationary.md](close-view-stationary.md).
4. **Controls.** Closer and Farther remain visible during an activity offer. There they only change the view, and the offer sits above them.
5. **Reasons and retry.** Lines are specific to each state: asleep, sleepy, annoyed, a break with a countdown in seconds, reacting, humming, busy, moving or not yet trusting. A refusal line adds the matching retry step. Once nothing stands in the way, the room line reads "It looks settled. Try Closer."
6. **One message at a time.** Discovery notices wait until the approach, contact or refusal line ends. Dock buttons no longer repeat their visible label as a tooltip that covered the neighboring label. Help keeps its explanatory tooltip.

```text
on Closer: if below the closest step, zoom one step; if the room is idle, begin
on begin: resting, annoyed or on a break -> request space; busy -> state the reason, remain ready
on a step change, a resize, or an offer opening or closing: held view = FRAME placed low between the top inset and the prompt
each frame, only while a poke reaction or an approach/contact phase moves the blob: held view nudged to keep FRAME (else BODY) in the area; the zoom may only shrink to fit (see close-view-stationary.md)
while petting: rock follows strokes; add sin(t / 1.8 s) sway and |sway| squash after 0.45 s
after a refusal, while still rubbing: when the turn has finished and the stroke continues, refuse again
discovery notice: queue while an approach, contact or refusal line is showing
```

Framing follow-up from the desktop session: the room's walking bounds let the blob stand flush against the window's side, so a camera limited to the room couldn't keep it whole. The wall and floor are now drawn 27% beyond the sides and bottom. A close view may pan into that drawn margin when it needs to. Placement and walking bounds are unchanged. At the very front of a portrait room, the blob's perspective scale would exceed the space between the controls at 1.36×, so the zoom is reduced just enough to keep its silhouette whole. When there's room, the frame also keeps headroom for a Stretch or hat. A fixed 153-pixel prompt reserve stops caption changes from moving the view. An approach interrupted because the blob became busy now ends with the reason and Closer ready, as at the start. Sleepiness and annoyance still lead to a request for space.

#### Walking bounds, held view, offer bubble and readiness (owner-approved follow-up)

The owner approved a walking bounds correction and four related fixes.

- **Visible walking band.** The blob's own walking (wander, observation legs and the refusal retreat) keeps its pose inside the window at 1.00×, scaled by the depth's perspective, so the band is widest at the back. *Superseded by the final adjustments below:* the band first allowed for the widest reaction (the puffer huff, `VISIBLE_HALF_WIDTH` = 189), which left portrait only 60% / 45% / 28% of the floor width at back / middle / front.
  - The blob also stops short of standing behind Closer and Farther in the full view. Only the region directly in front of the controls, widened by the blob's widest pose, is reserved.
  - Furniture placement keeps the whole floor. Routes to furniture may still use the whole floor, so every approach anchor stays reachable. The diagnostic movement keys also keep the whole floor.
  - A blob already outside the band, after a rotation or a poke reaction, walks back in by at most its own step, so it never jumps. Poke reactions and the run-and-hide reaction are unchanged.
- **Retreat away from the player.** A refusal now backs straight away into the room first. Moves back and to the side, then sideways, remain fallbacks when the way back is blocked. Moving straight back makes the blob smaller and higher in the frame, and with the low framing the held view doesn't need to follow it.
- **Offer bubble.** The bubble keeps a 9-pixel gap and its tail from everything the blob draws, including a worn hat. It sits above the head when there's room under the top controls, otherwise in the band between the blob's feet and the controls, and it never reaches below the controls. While an offer is open, the close view reserves the bubble's height above the head. That reframes the view once when the offer opens and once when it closes; this is the one event-driven camera change.
- **Readiness cue.** While the blob invites a rub (the lean-in and the "Another rub?" invitation), a warm floor glow fades in under it over 0.45 seconds and breathes over 2.7 seconds. Reduced Motion shows it steady. It fades when the invitation ends.

```text
free step: x within ±(W/2 − 9 − 189·scale(depth)); depth in front of the controls only to either side
           (if already outside: move back in by at most the step length)
furniture route or diagnostic keys: whole floor
retreat goals: back, back-left/right, then sideways; each kept in the band
offer: above the head (gap 9 + tail 12) if it fits below the top inset; else between the feet and the controls
readiness: glow = fade(NEAR or MORE) × (0.09 + 0.036·sin(t·2π/2.7)); steady with Reduced Motion
```

**Status:** Implemented on #106 by Claude. The relationship visit, return and first-minutes scenarios pass. The first-minutes scenario now runs at the logical portrait size of 720 × 1280. It also checks four things: the walking band at each depth, an outward-step budget during all of the blob's own walking, a straight-back retreat with a still view, and offer clearance at both steps. `fast` and `animation` pass.

**Repeated desktop playtest (about 15 minutes, Windows, ordinary mouse, fresh profile):**

- The first approach asked for space and taught Farther.
- After the break countdown, the blob invited a rub about 3 minutes after the first launch. That time includes a mid-session rebuild.
- Held petting, the sway, the "loving this" line, the repeat invitation, and the reasoned, repeating refusal all read correctly in portrait and landscape.
- Reduced Motion removed the tilt.
- Closer and Farther stayed with an activity offer and changed only the view.
- A discovery notice gave way to the approach line.
- No tooltip covered the dock.

[Desktop evidence](../docs/art-references/contact-camera/desktop-fixes/)

**Walking bounds desktop playtest (about 15 minutes, Windows, ordinary mouse, fresh profile, portrait then landscape):**

- Wandering and waking walks kept the whole blob inside the window.
- At the front, the blob stopped behind the controls instead of under them.
- A refusal backed straight into the room while the view held still.
- The view also held while the blob woke and walked away at the closest step.
- The offer bubble kept its gap at the full view and at the closest step, where the view reframed once and returned when the offer ended.
- The glow marked both invitations and stayed steady with Reduced Motion.

[Evidence](../docs/art-references/contact-camera/walking-bounds/)

#### Rest timing, wider floor and the player's view (owner-directed final adjustments)

The owner asked to:
- prevent voluntary invitations as sleep approaches;
- let accepted interactions finish before ordinary rest, while keeping the blob's ability to withdraw;
- maximize portrait floor space without clipping;
- preserve the player-controlled camera view.

- **No invitations near sleep.** While fewer than 18 awake seconds remain before drowsiness (`INVITE_LEAD`), the blob makes no invitation of its own:
  - no welcome;
  - no tune offer;
  - no lean-in after Closer;
  - no "Another rub?".
  
  Closer then says "It's getting sleepy. Try again after its nap." and stays available. An approach already watching ends the same way. The player can still ask for a tune from the Handbook.
- **Accepted interactions finish first.** From the moment the blob lets the player come closer (MOVE) through the lean-in, the pet and the repeat invitation, the companion's tiredness countdown pauses, for at most 36 seconds per approach (`REST_HOLD_LIMIT`). Naps and waking are untouched. The blob can still withdraw at any time, for annoyance, a refusal or a reaction. Once the cap is reached, tiredness resumes, and drowsiness ends contact with the usual sleepy reason.
- **Wider floor without clipping.** The walking band now allows for the walking and idle poses only. Their widest measured pose is 126 pixels from the center at depth scale 1; the band keeps `VISIBLE_HALF_WIDTH` = 135 plus the 9-pixel margin. Any wider pose is pushed off the window edge as it widens, so the whole blob stays visible, and the view does not move. That covers touch reactions such as the puffer huff, leaning into contact and refusal turns. The run-and-hide and free-jump exits, and furniture poses, are left alone. Portrait floor width at back / middle / front: measured 71% / 60% / 48% (previously 60% / 45% / 28%). *Collision-safe (after Codex's review of `888a3ae`):* the push moves the whole reaction path only as far as the room's own navigation sweep (`RoomNavigation.walk_step`) allows. The sweep is checked for both the anchor and the reaction's destination, at the current depth, within the floor bounds, so it stops at a furniture footprint's clearance. Furniture routes and the bed approach are never pushed, because they may use the whole floor. Where furniture blocks the push, part of a wide pose may still reach past the window. Collision safety takes precedence. Landscape, computed from the same formula: about 90% / 87% / 83% (previously 87% / 83% / 77%).
- **Player-controlled view.** At a Closer step, the blob's own walking (wander and retreat) stays inside the part of the room that the player's chosen view shows. The held view therefore never pans to follow it. A leg that the view or the band mostly blocks (less than half of the intended step remains) ends there instead of creeping along the edge. The view limit uses the same rectangle the held view frames: with headroom when that fits, otherwise the silhouette. The full 1.00× view is unchanged. The one remaining automatic change keeps the blob whole: the zoom eases out when the blob is too large to fit between the controls.

```text
near_sleep = awake_seconds < 18
voluntary invitation (welcome, offer, lean-in, repeat) only if not near_sleep
Closer while near_sleep: hint "getting sleepy", Closer stays enabled
rest countdown paused while phase in {MOVE, NEAR, PET, MORE} and hold < 36 s
walking band: x within ±(W/2 − 9 − 135·scale(depth))
every frame (except run, free jump, furniture): if pose half-width reaches past W − 9, shift the pose inward
close step: free step clamped so the framed body stays inside the held view; blocked leg ends
```

**Status:** Implemented on #106 by Claude. Verification:
- The first-minutes scenario now also checks five things:
  - an accepted pet holds tiredness;
  - the hold is capped;
  - a blob nearing sleep refuses an approach with the new reason;
  - there is no tune offer near sleep;
  - a puffer huff at the front edge stays whole.
- Every displayed frame stays inside the window, and close-step walking never pans the held view.
- *Review fix:* `room_arrangement` now places a bed just inward of the band's front edge in portrait. It plays the two widest reactions (puffer huff, flatten) there and checks four things: no frame inside the bed's clearance, the same bed route before and after, the same trip-limit verdict, and a completed walk to furniture. With the earlier push, the test reproduces the review finding: up to 65.5 px into the bed, after which no furniture anchor is reachable.
- *Hosted CI on `e3e9211`* failed in the relationship `return` scenario: "let any autonomous stroll finish". It was intermittent: 3 of 8 local runs, and 1 of 8 at `888a3ae`, whose CI had passed by chance. Cause: at a Closer step, a forward leg blocked by the view kept only a sideways remainder that shrank without ever arriving, so the blob crept along the edge with `walking` true indefinitely. Fixed by the mostly-blocked rule above. A new first-minutes check drives one such leg; it fails under the previous rule (no end, and one pan). Afterwards, visit then return passed 24 of 24 and first-minutes 16 of 16.
- Each new check was shown to fail with its fix removed:
  - the hold check reproduces the playtest's lapsed invitation;
  - the edge check reports 47.8 px past the window;
  - the view check reports 36 pans.
- `fast`, `animation`, the Python suite, `check_discovery.py` (all scenarios) and the targeted movement suites pass.
- No desktop playtest was run for these final adjustments: desktop control could not be approved remotely.

**Still open:**

- In the old 432 × 768 test view, which is smaller than any logical game size, a mid-room blob and the offer bubble cannot both fit at the full view. The bubble then takes the highest place.
- The `workflow` suite fails in the release-aesthetic fixture on `main` too (`blob_animationplayer.gd`). #106 adds a `blob.gd` conflict there; it predates these fixes. That is release integration work.
- A physical touchscreen and macOS remain untested.

## Windows verification and playtest

In the live returning Windows game, both Closer presses visibly changed the rendered room window. Native mouse drags produced the blob's repeat invitation, the second rub, and two visible refusals when rubbed without consent. The desktop driver releases after each drag, so a continuous long physical hold needs a separate manual check. The rendered relationship fixture held and reversed a rub for more than 18 seconds while the idle scheduler was due, then verified the repeat, two fresh refusals, and Reduced Motion. The fallback renderer passed the same scenarios. A physical touchscreen remains untested. [Rendered screenshots and motion capture](../docs/art-references/contact-camera/README.md)

From this checkout, run the existing isolated launcher. Set `-Godot` to your workstation's installed Godot executable if it is outside PATH.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName proximity-review -Fresh -Orientation portrait
```

To continue the same visit history, omit `-Fresh`. To try the wide layout, use `-Orientation landscape`. Sleep entry and general animation transitions remain deferred. M4 stays paused.
