# Physical contact and approach camera

**Status:** Revised after the owner playtest for [draft #106](https://github.com/miguelxhubgitty/dont-touch-me/pull/106), based on the playtested content in [#105](https://github.com/miguelxhubgitty/dont-touch-me/pull/105). Existing relationship progress, consent criteria, boundaries and annoyance remain authoritative.

On the blob, a quick tap or click still pokes. After the blob explicitly welcomes contact, press and hold on its body and rub across it. Contact follows the held gesture and ends on release or when the pointer leaves the body. A still hold and an uninvited rub do not count as petting or a poke. One pointer owns the gesture at a time. Letting go, giving space or opening another view frees it.

The first #106 candidate tied zoom to the relationship phase, so refusal and release also pulled the camera away. The owner asked for explicit **Closer** and **Farther** controls. Closer starts the existing respectful approach and advances it once the blob is ready. Farther widens the view and honors a request for space when one is active. The chosen distance persists through refusal, release and idle. A refusal sends an awake, freely movable blob a short distance away along the room's navigation. If it cannot move safely, its refusal still stands. Reduced motion keeps fixed framing and a readable contact expression without rocking.

Menus, observation and duet prompts keep the selected room view. Arrange temporarily uses the full floor view for placement, then resumes the selected distance. The camera choice applies to the current visit. Consent stays transient across interruptions and resizing.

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

The ordinary Windows game was played across a fresh portrait visit and a returning landscape visit. With mouse clicks, the first refusal moved the blob away while the framing stayed close, and Farther widened the room. The returning visit reached renewed consent, including the blob's independent welcome. The desktop drag action was too brief to qualify as a held rub. In the rendered game fixture, held mouse and simulated touch events verified the full rubbing gesture, both stroke directions, release, continued framing, and reduced motion. The fallback renderer passed the same relationship scenarios. [Rendered screenshots and motion capture](../docs/art-references/contact-camera/README.md)

The Windows fast suite passed 14 Godot suites and 12 scenarios. The discovery regression covers ordinary room arrangement, earned rewards, duet behavior, tutorial replay and persistence. A physical touchscreen and the owner's assessment of gesture feel remain open.

From this checkout, run the existing isolated launcher. Set `-Godot` to your workstation's installed Godot executable if it is outside PATH.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName contact-revision -Fresh -Orientation portrait
```

To continue the same visit history, omit `-Fresh`. To try the wide layout, use `-Orientation landscape`. Sleep entry and general animation transitions remain deferred. M4 stays paused.
