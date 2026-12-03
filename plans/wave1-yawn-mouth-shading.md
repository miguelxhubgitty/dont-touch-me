# Wave 1: Darker Interior Mouth Shading for Yawn

Status: **Implemented in branch (`antigravity/wave1-yawn-mouth`), awaiting review/merge.**
Design authority: `ART_BIBLE.md`, `plans/idle-stage-2.md`, `plans/animation-polish-stage-3.md`, and Wave 1 visual review approval (`2026-12-03`).

## Player-Visible Behavior
- During `SpecialIdle.YAWN`, the open mouth now shows a deeper muted plum-rose interior cavity (`#7D3B49` with a subtle `#924A59` midtone), a convex `#D98E9A` lower tongue cushion, and a soft `#E6A6B1` tongue crest highlight when opened past `0.35`.
- At rest, outside Yawn, and after the `0.036 s` startled-blink interruption closure, the mouth remains absent.
- Existing Yawn mouth contour width (`29 * 0.85 * 0.9`), peak height (`2 * 36.5 * 0.85 * 0.9`), `1.98 s` timing, `0.5 s` peak shudder, hit detection, and audio are unchanged.

## Current Behavior & Source References
- Procedural renderer (`scripts/blob.gd`): `_set_yawn_mouth()` builds the 96-vertex `yawn_mouth` contour centered at `(0, -66)` and `_draw()` previously drew a single flat `YAWN_PINK` (`#D98E9A`) polygon.
- Authored renderer (`scripts/blob_animationplayer.gd`): `mouth: FlatPolygon2D` (under `Breathing`) displayed `yawn_mouth` in flat `YAWN_PINK`.

## Pseudocode
```text
_yawn_opening_ratio(mouth_poly):
  return clamp((mouth_poly[24].y - mouth_poly[72].y) * 0.5 / MAX_HALF_H, 0, 1)

_yawn_tongue_polygon(mouth_poly):
  if opening <= 0.02: return []
  arch convex dome from inset(mouth_poly[45]) to inset(mouth_poly[3])
  append inset(mouth_poly[4..44]) along lower rim

_draw_yawn_mouth(canvas):
  draw mouth_poly with YAWN_SHADOW
  draw inset_mid(mouth_poly) with YAWN_CAVITY_MID
  draw tongue if non-empty with YAWN_PINK
  draw small tongue highlight oval if opening > 0.35 with YAWN_TONGUE_HI

Authored renderer (blob_animationplayer.gd):
  mouth (YAWN_SHADOW) owns child FlatPolygon2D nodes mouth_mid, mouth_tongue, mouth_highlight
  updating mouth.polygon + child polygons in _update_pose() when mouth.visible
```

## Edge Cases & Acceptance Criteria
- Mouth closes during `0.036 s` startled Yawn interruption without leaving stale tongue/highlight layers visible (`mouth.visible` gates all child layers; `opening <= 0.02` clears tongue, `<= 0.35` hides highlight).
- Identical shading geometry in both `use_adobe_idle = true` (`FlatPolygon2D` children) and `use_adobe_idle = false` (`_draw_yawn_mouth`).
- Passes `tests/run.ps1 fast -Quiet` and `tests/run.ps1 animation -Quiet`, plus real-game rendered inspection of both renderers at peak Yawn (`t = 0.88 s`).
