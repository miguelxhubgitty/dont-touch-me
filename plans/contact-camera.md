# Physical contact and approach camera

**Status:** Implemented for owner review on `codex/contact-camera`, based on the playtested content in [#105](https://github.com/miguelxhubgitty/dont-touch-me/pull/105). Existing relationship progress, consent criteria, boundaries and annoyance remain authoritative.

On the blob, a quick tap or click still pokes. After the blob explicitly welcomes contact, press and hold on its body and rub across it. Contact follows the held gesture and ends on release or when the pointer leaves the body. A still hold and an uninvited rub do not count as petting or a poke. One pointer owns the gesture at a time. Letting go, giving space or opening another view frees it.

The room view eases toward the blob when the player approaches and moves closer, and eases back when the player gives space. This is a viewport transform with bounded framing. The HUD stays screen-fixed. Reduced motion keeps the default view. Focus loss, menus, Arrange and resizing return the camera to the base transform for their own input rules.

```text
room pointer starts on body: remember time, pointer and current permission
while held: measure deliberate motion inside the displayed body in local units
    if still eligible, long enough and stroke is sufficiently long: enter contact
on release: finish contact or dispatch a quick, still tap through existing poke logic
on interruption: cancel captured input and preserve only confirmed relationship facts
each update: ease from current camera to the approach phase target, or return to the base view
```

## Windows verification and playtest

The Windows fast suite passed 14 Godot suites and 12 scenarios. The discovery regression passed, including ordinary-player room arrangement, discovery and rewards, duet behavior, tutorial replay and persistence. The rendered relationship fixture used a fresh 432 × 768 portrait visit and a separate returning 1280 × 720 landscape process. It checked fixed HUD, transformed hits, quick pokes during a welcome, still holds, consensual mouse and simulated touch rubbing, pointer exit, release, reduced motion, orientation reset and saved comfort. A procedural-renderer relationship rerun covered the same gesture and camera checks. [Rendered captures](../docs/art-references/contact-camera/README.md)

From this checkout, run the existing isolated launcher. Set `-Godot` to your workstation's installed Godot executable if it is outside PATH.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName contact-review -Fresh -Orientation portrait
```

To continue the same visit history, omit `-Fresh`. To try the wide layout, use `-Orientation landscape`. A physical touchscreen and owner feedback on gesture feel and camera pacing remain open. The abrupt transition into sleep remains deferred.
