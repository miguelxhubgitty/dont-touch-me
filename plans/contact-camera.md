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
3. **Framing.** Each step still centers on the blob when Closer is pressed. The camera then moves only as much as needed to keep a ground-anchored frame visible between the top controls and the approach prompt. The frame is sized for a full Stretch and a worn hat, and the camera never shows past the room's edges. *This changes the earlier rule that the framing stays fixed while the blob moves.* A refusal walk is still visible, but the camera pans just enough to keep the blob in view.
4. **Controls.** Closer and Farther remain visible during an activity offer. There they only change the view, and the offer sits above them.
5. **Reasons and retry.** Lines are specific to each state: asleep, sleepy, annoyed, a break with a countdown in seconds, reacting, humming, busy, moving or not yet trusting. A refusal line adds the matching retry step. Once nothing stands in the way, the room line reads "It looks settled. Try Closer."
6. **One message at a time.** Discovery notices wait until the approach, contact or refusal line ends. Dock buttons no longer repeat their visible label as a tooltip that covered the neighboring label. Help keeps its explanatory tooltip.

```text
on Closer: if below the closest step, zoom one step; if the room is idle, begin
on begin: resting, annoyed or on a break -> request space; busy -> state the reason, remain ready
each frame: camera target = focus shift, nudged to keep FRAME between the top inset and the prompt, clamped to the room
while petting: rock follows strokes; add sin(t / 1.8 s) sway and |sway| squash after 0.45 s
after a refusal, while still rubbing: when the turn has finished and the stroke continues, refuse again
discovery notice: queue while an approach, contact or refusal line is showing
```

Framing follow-up from the desktop session: the room's walking bounds let the blob stand flush against the window's side, so a camera limited to the room couldn't keep it whole. The wall and floor are now drawn 27% beyond the sides and bottom. A close view may pan into that drawn margin when it needs to. Placement and walking bounds are unchanged. At the very front of a portrait room, the blob's perspective scale would exceed the space between the controls at 1.36×, so the zoom is reduced just enough to keep its silhouette whole. When there's room, the frame also keeps headroom for a Stretch or hat. A fixed 153-pixel prompt reserve stops caption changes from moving the view. An approach interrupted because the blob became busy now ends with the reason and Closer ready, as at the start. Sleepiness and annoyance still lead to a request for space.

**Status:** Implemented on #106 by Claude. The relationship visit, return and first-minutes scenarios passed eight times in a row after the final framing change. `fast` and `animation` pass.

**Repeated desktop playtest (about 15 minutes, Windows, ordinary mouse, fresh profile):**

- The first approach asked for space and taught Farther.
- After the break countdown, the blob invited a rub about 3 minutes after the first launch. That time includes a mid-session rebuild.
- Held petting, the sway, the "loving this" line, the repeat invitation, and the reasoned, repeating refusal all read correctly in portrait and landscape.
- Reduced Motion removed the tilt.
- Closer and Farther stayed with an activity offer and changed only the view.
- A discovery notice gave way to the approach line.
- No tooltip covered the dock.

[Desktop evidence](../docs/art-references/contact-camera/desktop-fixes/)

**Still open:**

- In the full 1.00× view, the walking bounds can still put part of the blob past the window edge. Changing those bounds affects movement and placement, so it needs owner approval.
- The offer bubble can touch the top of the blob at the closest view.
- The readiness cue is text only.
- A physical touchscreen and macOS remain untested.

## Windows verification and playtest

In the live returning Windows game, both Closer presses visibly changed the rendered room window. Native mouse drags produced the blob's repeat invitation, the second rub, and two visible refusals when rubbed without consent. The desktop driver releases after each drag, so a continuous long physical hold needs a separate manual check. The rendered relationship fixture held and reversed a rub for more than 18 seconds while the idle scheduler was due, then verified the repeat, two fresh refusals, and Reduced Motion. The fallback renderer passed the same scenarios. A physical touchscreen remains untested. [Rendered screenshots and motion capture](../docs/art-references/contact-camera/README.md)

From this checkout, run the existing isolated launcher. Set `-Godot` to your workstation's installed Godot executable if it is outside PATH.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName proximity-review -Fresh -Orientation portrait
```

To continue the same visit history, omit `-Fresh`. To try the wide layout, use `-Orientation landscape`. Sleep entry and general animation transitions remain deferred. M4 stays paused.
