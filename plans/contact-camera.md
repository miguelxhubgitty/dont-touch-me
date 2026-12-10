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

## Windows verification and playtest

In the live returning Windows game, both Closer presses visibly changed the rendered room window. Native mouse drags produced the blob's repeat invitation, the second rub, and two visible refusals when rubbed without consent. The desktop driver releases after each drag, so a continuous long physical hold needs a separate manual check. The rendered relationship fixture held and reversed a rub for more than 18 seconds while the idle scheduler was due, then verified the repeat, two fresh refusals, and Reduced Motion. The fallback renderer passed the same scenarios. A physical touchscreen remains untested. [Rendered screenshots and motion capture](../docs/art-references/contact-camera/README.md)

From this checkout, run the existing isolated launcher. Set `-Godot` to your workstation's installed Godot executable if it is outside PATH.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName proximity-review -Fresh -Orientation portrait
```

To continue the same visit history, omit `-Fresh`. To try the wide layout, use `-Orientation landscape`. Sleep entry and general animation transitions remain deferred. M4 stays paused.
