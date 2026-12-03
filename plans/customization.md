# Customization: inventory, wearables and furniture (proposal)

Status: **Approved by the owner 2026-12-03: head, face, neck and back slots; the existing vault placeholder hat; the proposed reaction rules for the prototype, subject to visual review; deformation, layering and both renderers; C1 first, with the wardrobe UI and final furniture placement deferred until reviewed; no waiting for original art. C1 implemented on `claude/customization-plan` (PR #83, stacked on #81), awaiting visual review.**
Base: `origin/main` at `f487c84`. Workstream 3 of 3; roadmap tasks T12, T14 and T15 (features
F12, F14, F15). Object-dependent activities (T13, F13) and modular anatomy beyond one prototype
part are out of scope here.

Each implementation step below gets its own approval and PR. Nothing ships to players until an
approved step adds a way to obtain and equip items.

## Principles

- **Gameplay never depends on art.** Items are data with stable IDs. Visuals are looked up by
  `asset_id` through an asset map, so placeholders can be swapped for approved originals by
  changing only the map and the image (the zero-logic-change rule in the `adobe-production` skill's
  two-track pipeline).
- **Placeholders until approved originals exist.** Palette-matched geometric placeholders
  (`license_type: placeholder`, `shippable: false`). The asset gate (`validate_asset_gate.py
  --mode release`) blocks any placeholder from a store build.
- **No change to existing reactions, hit areas, audio or approved artwork.** Attachments are
  cosmetic in the first steps: they never change where a poke lands.

## Current behavior (source)

| Area | Source | Consequence |
|---|---|---|
| Authored body | `scenes/blob/blob.tscn`: `AdobeBlob` → `Breathing` (Node2D animated by `BreathingPlayer`) → `Body` (Sprite2D) and `Eyes` | Anything parented under `Breathing` inherits squash, stretch and breathing automatically |
| Authored reactions | `blob_animationplayer.gd`: 18 `AUTHORED_REACTIONS`; `MODEL_EYE_REACTIONS` (FLATTEN, TURN, STOP, SIGN, BOX, RUN, WAKE, RECOIL, PUFFER_HUFF) drive eyes from the model; `Props` (sign, box) and `TurnDetails` overlay nodes | Reactions that hide, turn or cover the body need an explicit attachment rule |
| Fallback body | `blob.gd` draws procedurally from `body_position`, `body_scale`, `body_angle` and `_silhouette()` | Attachments need anchors computed from those values in the fallback path |
| Hit testing | `contains_touch()` in both renderers; box flaps block or allow (`BoxHit`) | Unchanged: attachments are excluded from hit tests |
| Stage | `STAGE_MARGIN` 190 px; SLIDE, JUMP and RUN move the body; landscape and safe-area HUD | Furniture must stay clear of movement paths and the HUD |
| Proven prototype | Private art pipeline Demo 3A: a hat under a `HeadAnchor` child of `Breathing` stayed at least 66.5 px above the eyes through breathe, stretch-yawn and a mid-yawn recoil, with 0.00 px fallback error over 108 frames (disposable scene, not in this repo) | The authored-path approach is validated; the fallback path and real reactions are not yet |

## Data model (independent of visuals)

```text
res://data/items.json   (catalog, stable IDs, validated at load)
item: {id, kind: wearable|furniture, slot, tags[], asset_id, layer_rules?, unlock?}
  wearable slots: head, face, neck, back          (proposed first set)
  furniture slots: floor_left, floor_right, wall  (fixed room slots, no free placement)

state (one "customization" save section, see plans/save-system.md):
  owned:     {item_id: count}
  equipped:  {wearable_slot: item_id}
  placed:    {room_slot: item_id}
```

Pure logic in `scripts/customization/` with no nodes or textures: `own`, `equip`, `unequip`,
`place`, `remove`, each validated (owned, slot matches, one item per slot, no duplicates). Unknown
IDs from an old or newer catalog are kept in the save but not shown. Unlock conditions come from
the future discovery/unlock system (T02); until then, items can only be granted by test fixtures.

## Visual binding

```text
assets/asset_map.json  (two-track contract: asset_id -> active_path, track, license_type,
                        shippable, status, dimensions, sha256, pivot, anchor)

AttachmentLayer (presentation only):
    on equipment change: for each slot, look up item.asset_id -> texture, pivot
    authored renderer: attach a Sprite2D under Breathing/<Anchor> (HeadAnchor, FaceAnchor, ...)
    fallback renderer: each frame, anchor = body_position + rotate(body_angle,
                       unit_anchor * body_radius * body_scale); draw the texture there
    per reaction: apply the attachment's rule (below); never touch reaction timing or hit tests
```

Anchors are defined once in body-normalized coordinates (for example `head_top = (0, -0.92)` of
the resting outline), so both renderers agree. A test compares the authored and fallback anchor
positions frame by frame, as Demo 3A did.

### Reaction rules (to be confirmed visually per reaction during step C1)

| Reaction or idle | Default wearable rule |
|---|---|
| Breathing, BLINK, SIDE_EYE, IRRITATED, DONT, SERIOUSLY, SHAKE, SLIDE, JUMP, RECOIL, WAKE, Stretch, Humming, Yawn, sleep idles | Follow the anchor (inherits deformation) |
| SQUISH, FLATTEN | Follow, with the anchor clamped to the visible outline |
| TURN | Swap to a back view if the item has one, else hide while turned |
| BOX | Hide while inside the box; reappear on exit |
| RUN (off-stage) | Follow while visible |
| PUFFER_HUFF | Hide while spikes are out (or a puffed variant if one is drawn) |
| STOP, SIGN | Follow; the sign and props stay in front |

Face items (glasses) also follow the eye rules: hidden when both eyes are fully closed only if the
art requires it. Each rule is data on the item (`layer_rules`), with the table above as defaults.

## Furniture

Fixed room slots on the existing stage, in landscape and portrait, each with a reserved rectangle
that stays outside the blob's movement paths (SLIDE travel, JUMP arc, RUN exit) and the HUD safe
areas. Furniture is drawn behind or in front of the blob by slot. It does not react or block
movement in this workstream; behavior with objects is T13.

## Steps (each needs its own approval and PR)

| Step | Scope | Depends on |
|---|---|---|
| C0 | This plan approved; the owner chooses the first item set and slots | — |
| C1 | Attachment prototype in the real game: one placeholder hat on `head`, both renderers, every reaction and idle; equipped only through a test fixture or a scenario step (no player UI) | Scenario runner (rendered captures) |
| C2 | Catalog, inventory and equipment logic plus the `customization` save section; still no player UI | Save system, C1 |
| C3 | Minimal wardrobe panel in the Settings style, equipping owned placeholder items | C2; owner UX approval |
| C4 | Fixed furniture slots with one placeholder object, saved placement | C2 |
| C5 | Replace placeholders with approved originals via `asset_map.json` only | Approved artwork (owner sign-off) |

## Tests (per step)

- Logic: equip, unequip, place and remove rules; invalid and unknown IDs; save round trip and
  migration (headless, `fast`).
- Rendering (scenario runner, render mode): one capture per reaction and idle with the hat
  equipped, in both renderers, combined into one review board; numeric anchor drift between
  renderers below 1 px; hat clearance above the eyes.
- Hit regression: `adobe_hit_outline_audit`, `adobe_idle_hits` and `behavior` unchanged with an
  item equipped.
- Asset gate: `validate_asset_gate.py --mode prototype` in CI for placeholders; `--mode release`
  must fail while any placeholder is referenced.

## Acceptance (C1, the first implementation step)

1. One placeholder hat stays attached through all 18 reactions and the special idles in the
   authored and fallback renderers, following the reaction rules above, shown on one review board.
2. No change to reaction timing, hit areas, audio or approved art; `animation` and `fast` pass.
3. Without an equipped item, rendering is pixel-identical to `main` (existing fingerprints).

## Open decisions for the owner

1. First wearable slots (`head`, `face`, `neck`, `back`) and the first item (a hat is proposed,
   matching Demo 3A).
2. The reaction rules table, especially TURN, BOX and PUFFER_HUFF.
3. Furniture slot positions and whether furniture comes before or after the wardrobe UI.
4. Placeholder style: plain palette shapes drawn in Godot, or the existing vault placeholders.

## C1 implementation record (2026-12-03)

- **Data and assets:** `assets/customization/asset_map.json` (one entry, `wear-hat-demo`: prototype track, `license_type: placeholder`, `shippable: false`, SHA-256 `109709af…`, pivot `(80, 96)`). The placeholder PNG is copied byte-for-byte from `WANDIEL-Vault/01-LIBRARY/art-2d/placeholders/` into `tests/assets/customization/`, which every export preset already excludes; `scripts/customization/asset_catalog.gd` also refuses non-shippable assets outside debug builds. The skill's `validate_asset_gate.py` passes in prototype mode and fails in release mode, as intended.
- **Runtime:** `scripts/customization/attachments.gd`, created only when something is equipped. Authored renderer: one `Sprite2D` per slot under `Breathing`, so it inherits every AnimationPlayer squash, stretch, tilt and reaction transform; "back" items go behind the body. Fallback renderer: drawn inside the blob's `_draw` with the body transform, behind the body for "back" and in front of the face but behind the sign and box for the others. Hooks: `blob.gd` gains `attachments`, `equip_attachment`/`unequip_attachment` and two draw calls; `blob_animationplayer.gd` refreshes attachments at the end of each pose. No change to timing, hit tests or audio.
- **Rules as implemented:** hidden while the box is up and while Puffer-huff spikes are out; fades with TURN like the eyes and is hidden when fully turned; follows every other reaction and idle. Speech bubbles and the sign stay in front.
- **Equipping:** test fixtures and the scenario runner only (new `equip`/`unequip` steps and an `attachments` field; `tests/scenarios/hat_wake.json`). No player UI.
- **Evidence (Windows, Godot 4.7.2):** `customization_attachments` passes 1,822 checks across all 18 reactions (12 samples each), five special idles, sleep and Sleep Twitch, in both renderers: the hat's anchor stays on the deformed body outline (worst 0.0 px), the rules hold, and hit tests are identical with and without the hat at 17 × 18 points per state. Hat-less renders are byte-identical to the same scenario without the hooks. `animation` (23 suites), `fast` (8 suites + 3 scenarios) and `release` pass. Review board: `test-output/customization-c1/review-board.png` (authored rows first, fallback rows below, 52 states).
- **For visual review:** (1) the hat currently deforms with the body, so it flattens with FLATTEN and stretches tall in the Stretch idle; a per-item "rigid" option (follow position and tilt, not squash) is a small follow-up if preferred. (2) The placeholder art carries a "STOCK HAT" label by design. (3) The face, neck and back anchors are provisional until their first items exist.

## C1 review follow-up (2026-12-03)

Owner decision: C1 is approved technically, not artistically; final placement, scale and fit come later (art refinement handled separately). Required and now implemented:
- **Per-accessory fit in data:** each asset in `asset_map.json` has `fit` = `slot`, `mode`, `offset` (px), `scale`, `rotation_degrees`, applied around the asset's `pivot`. Missing fields take neutral defaults; an unknown mode, zero scale or an item declared for another slot is refused.
- **Rigid and deformable modes:** `deform` follows the body's squash, stretch and tilt (authored: child of `Breathing`). `rigid`, the default and the hat's setting, sits on the deformed anchor point and follows tilt but keeps its own scale (authored: sibling of `Breathing`, placed from its transform each pose). Both renderers use the same `placement()` function.
- **No hardcoded positions:** slot anchors and draw order moved from code to `assets/customization/slots.json` (`head` uses the top of the current body outline).
- **Evidence:** `customization_attachments` 3,000 checks, now including: hats default to rigid, rigid placement keeps its scale through FLATTEN, deform placement equals body transform × fit, offset/rotation/scale applied around the pivot, invalid fits refused, slot anchors read from data. The hat scenario still passes. The refreshed review board shows the rigid hat keeping its shape on the flattened body and in the Stretch idle. The blob.gd hooks are unchanged, so hat-less rendering stays byte-identical.
