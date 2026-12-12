# Customization: inventory, wearables and furniture (proposal)

Status: **Approved by the owner 2026-12-03: head, face, neck and back slots; the existing vault placeholder hat; the proposed reaction rules for the prototype, subject to visual review; deformation, layering and both renderers; C1 first, with the wardrobe UI and final furniture placement deferred until reviewed; no waiting for original art. C1 implemented on `claude/customization-plan` (PR #83, stacked on #81), awaiting visual review.** **C1 merged 2026-12-08 (#83, `3e8d797`). C2 design approved by the owner 2026-12-08 (all six recommended decisions) and implemented with C2b on `claude/customization-c2-design` (PR #87), in review.**
Base: `origin/main` at `f487c84`. Workstream 3 of 3; roadmap tasks T12, T14 and T15 (features
F12, F14, F15). Object-dependent activities (T13, F13) and modular anatomy beyond one prototype
part are out of scope here.

Each implementation step below gets its own approval and PR. Nothing ships to players until an
approved step adds a way to obtain and equip items.

## Principles

- **Gameplay never depends on art.** Items are data with stable IDs. Visuals are looked up by
  `asset_id` through an asset map, so placeholders can be swapped for approved originals by
  changing only the map and the image (see `dual-reference-asset-generation` for asset
  replacement and catalog validation).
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

## C2 design: catalog, inventory, equipment and the `customization` save section (proposal, 2026-12-08)

Status: **approved 2026-12-08 (all six recommended decisions: `Customization` autoload; register at startup; `items.json` under `assets/customization/`; C2b now; asset gate with C5; first item `hat-stock-demo`). Implemented; see the implementation record below.** Base: `origin/main` at `3e8d797` (#81–#83 merged). Depends on `SaveStore` (#82) and C1 attachments (#83); restart evidence comes from the scenario `restart` step ([PR #86](https://github.com/miguelxhubgitty/dont-touch-me/pull/86)).

Player-visible behavior: **none.** There is still no wardrobe UI and no unlock source, so a player cannot own or wear anything; nothing is registered with `SaveStore` until something is granted, so the current game still creates no save file. Out of scope: wardrobe UI (C3), furniture placement (C4), accessory artwork and fit (art track, C5).

### Current behavior (source)

| Area | Source | Consequence for C2 |
|---|---|---|
| Visual equip | `blob.gd` `equip_attachment(slot, asset_id)` / `unequip_attachment(slot)`; `attachments.gd` | Takes an `asset_id`, not an item. Used only by tests and the `equip` scenario step. C2 keeps it as the presentation layer |
| Asset lookup | `asset_catalog.gd` `resolve()`: reads `asset_map.json`; refuses `shippable: false` outside debug builds | A placeholder item can exist in data but must be unavailable in a release build |
| Slots | `slots.json`: `head`, `face`, `neck`, `back` | The single source for wearable slot names |
| Save | `save_store.gd` `register(name, version, default, validate, migrate)`, `set_section()`; writes coalesced (0.9 s) and on close, pause, focus-out | A section that fails `validate` is set aside as `<name>.unreadable` and the feature starts empty, so the validator must check **types**, not catalog membership |
| Autoload names | `scenario_runner.gd` preloads `main.tscn` at compile time, before autoloads exist (found while building #86: `SaveStore` is not an identifier there) | Game scripts must reach autoloads with `get_node_or_null("/root/<Name>")`, or every test that preloads the scene fails to compile |

### Data

`assets/customization/items.json` (new; beside `asset_map.json` and `slots.json`, so one export rule covers all three):

```json
{
  "version": 1,
  "items": {
    "hat-stock-demo": {"kind": "wearable", "slot": "head", "asset_id": "wear-hat-demo", "tags": ["hat", "placeholder"]}
  }
}
```

- `id`: lowercase letters, digits and hyphens; stable forever once shipped (saves refer to it).
- `kind`: `wearable` only in C2. `furniture` is reserved for C4 and refused until then.
- `slot` must exist in `slots.json`; `asset_id` must be a string (it need not resolve: art never blocks logic).
- An item is **available** in a build when its asset resolves there. Placeholders are therefore available in debug and test builds and unavailable in release builds.

Save section `customization`, version 1:

```text
{"owned": {item_id: count 1..99}, "equipped": {slot: item_id}, "placed": {}}
```

`placed` is reserved for C4 (always `{}` in C2) so C4 needs no migration.

### Logic (pure, no nodes or textures)

`scripts/customization/item_catalog.gd` (static, like `asset_catalog.gd`) and `scripts/customization/inventory.gd` (RefCounted; state in, state out):

```text
validate_section(data) -> bool:            # types only; unknown ids and slots are allowed
    data is Dictionary with exactly owned, equipped, placed
    owned: text keys -> whole numbers 1..99
    equipped: text keys -> text values
    placed: Dictionary (must be empty until C4)

grant(state, id, n = 1) -> result:         # test fixtures only in C2; unlocks (T02) later
    refuse unknown id or n < 1;  owned[id] = min(owned.get(id, 0) + n, 99)

equip(state, id) -> result:
    refuse: unknown id, not wearable, not owned, not available in this build
    equipped[item.slot] = id               # replaces whatever was in that slot

unequip(state, slot) -> result:  erase equipped[slot] if present

visible_equipment(state) -> {slot: asset_id}:
    for slot, id in equipped: include only if id is known, owned, its slot still matches,
    and it is available in this build. Everything else stays in the data, unshown.
```

Results are a small enum (`OK`, `UNKNOWN_ITEM`, `NOT_OWNED`, `WRONG_KIND`, `UNAVAILABLE`, `BAD_COUNT`) so C3 can show messages without parsing text. Unknown items and slots from a newer or older catalog are **never removed** by any operation; only an explicit `unequip(slot)` removes that one key.

### Owner of the state, persistence and restore

Recommended: a second autoload, `Customization` (`scripts/customization/customization.gd`), listed after `SaveStore`.

```text
_ready():
    store = get_node("/root/SaveStore")
    state = store.register("customization", 1, DEFAULT, Inventory.validate_section)
    emit equipment_changed(Inventory.visible_equipment(state))

grant / equip / unequip(...):
    result = Inventory.<op>(state, ...)
    if result == OK:
        store.set_section("customization", state)     # write coalesced; close/pause flush
        if equipment changed: emit equipment_changed(visible_equipment(state))
    return result

blob.gd _ready (about 6 lines):
    customization = get_node_or_null("/root/Customization")
    if customization: connect equipment_changed -> _apply_equipment; _apply_equipment(customization.visible())
_apply_equipment(visible):
    for slot in slots: equip_attachment(slot, visible[slot]) if present, else unequip_attachment(slot)
```

- **No save file for players yet:** `register` alone writes nothing; the file appears only after a `grant`, which C2 offers to tests only. (Alternative if preferred: register lazily on the first grant.)
- **Why an autoload rather than state inside `blob.gd`:** the C3 wardrobe panel and future unlocks (T02) need the same state from outside the blob, and the blob is re-created by tests. The cost is one more autoload line in `project.godot`; the alternative keeps everything in `blob.gd` and moves it later.
- Restore happens on launch through the same signal, so the restart scenario covers "equipped item reappears after relaunch".

### Production JSON export requirements

Checked on `3e8d797` (2026-12-08):

1. **What ships today.** A throwaway `--export-pack "Windows"` (zip format, discarded afterwards) contains `assets/customization/asset_map.json`, `slots.json` and `audio/blob_events.json`, each **byte-identical** to the source, and nothing under `tests/` (so the placeholder PNG does not ship). Godot 4.7.2 treats `.json` as a resource, so `export_filter="all_resources"` already exports it; the earlier review note that customization JSON "will need" `include_filter` entries is not required for the current engine, but the release tooling neither declares nor checks these files.
2. **Precedent.** `audio/blob_events.json` is listed explicitly in every preset's `include_filter`, enforced by `release/tools/release.py` `audio_export_filters()` (also for the Web, Linux and macOS presets it generates) and checked inside the built pack by `inspect_audio_pack()`, with `tests/test_audio_export.py` and `tests/workflow.ps1` guarding the policy. `apply_aesthetics.ps1` keeps existing include entries.
3. **Requirement for C2 (recommended):** treat customization data the same way as the audio map:
   - add `assets/customization/*.json` to every preset's `include_filter` on `main` (five presets today; the release branch adds Web, Linux and macOS);
   - generalize the include rule in `release.py` (a small `RUNTIME_DATA` list next to `AUDIO_MAP`) so generated presets get it too, and add a pack check that each runtime data file is present and byte-identical;
   - extend the existing `test_committed_presets_match_generated_policy` test and the `workflow.ps1` assertion.
   This touches release tooling on `main` (not a release branch) and is listed separately (C2b) so it can be approved or deferred on its own.
4. **Placeholders in release builds.** `asset_catalog.gd` refuses `shippable: false` assets outside debug builds, so a placeholder item is unavailable there and `visible_equipment()` hides it; the data and any saved ownership survive. `validate_asset_gate.py --mode release` fails while `asset_map.json` holds a placeholder entry, and no release tool runs that gate today. Before C5 ships the first approved item, the release pipeline should run the gate restricted to assets referenced by available items (decision 5).
5. **Web and mobile.** `user://save.json` lives in IndexedDB (Web) and the app sandbox (Android, iOS). Persistence there stays a manual release check; the restart scenarios cover desktop only.

### Tests (C2)

- New suite `tests/customization_inventory.gd` (`fast`): catalog validation (ids, kinds, slots, duplicates, bad JSON), every operation and result code, unknown ids kept, count cap, `visible_equipment` with unknown, unowned, slot-mismatched and unavailable items, validator accepts unknown ids but rejects wrong types, a release-build simulation where placeholders are unavailable.
- Scenario runner: new steps `own: <item_id>`, `wear: <item_id>`, `take_off: <slot>` (through `Customization`, so they persist) and fields `owned`, `equipped`; the C1 `equip`/`unequip` steps stay for visual-only checks.
- Scenario `customization_restart` (`fast`, `save`): own and wear the hat; `restart: quit`; the hat is on (`attachments` has `head`, `equipped` is `{head: hat-stock-demo}`); take it off; `restart: background`; still off and still owned; plus a `save_fixture` with an unknown item and a newer-catalog slot that survive a relaunch and a write untouched.
- Regression: `fast`, `animation` (both renderers; hat-less rendering byte-identical) and the existing hit suites with the hat worn.
- Export (if C2b approved): `python` suite (`test_audio_export.py` extended) and `workflow`; one throwaway pack export showing the three JSON files present and byte-identical.

### Acceptance

1. With nothing granted, the game creates no save file and renders exactly as `main`.
2. Granted and worn items persist across quit, background and relaunch; a forced stop loses at most the last 0.9 s of changes.
3. Unknown, newer and unavailable items are never removed and never shown.
4. No wardrobe UI, unlock source, furniture placement or new artwork.

### Open decisions for the owner

1. `Customization` autoload (recommended) or state owned by `blob.gd`.
2. Register the section at startup (recommended; still writes nothing) or lazily on the first grant.
3. `items.json` under `assets/customization/` (recommended, one export rule) or `data/items.json` as first sketched above.
4. C2b release-tooling rule and pack check now (recommended) or when C5 ships the first approved item.
5. Asset gate in the release pipeline: add with C5 (recommended), scoped to assets referenced by available items.
6. First item id: `hat-stock-demo` (placeholder) — any naming convention you prefer for shipped items.

### C2 implementation record (2026-12-08)

- **Item definitions:** `assets/customization/items.json` (one item, `hat-stock-demo` → `wear-hat-demo` on `head`) read by `scripts/customization/item_catalog.gd`, which knows nothing about assets, slots' positions or ownership. Bad entries are skipped and listed in `problems`.
- **Inventory rules:** `scripts/customization/inventory.gd`, pure static functions over the saved data. It takes `lookup(id)` and `available(id)` callables instead of reading any catalog, so tests run it against a fake catalog.
- **Attachment settings:** unchanged (`asset_catalog.gd`, `asset_map.json`, `slots.json`, `attachments.gd`).
- **Autoload `Customization`** (`scripts/customization/customization.gd`, after `SaveStore` in `project.godot`) joins the three: availability = slot exists in `slots.json` and the asset resolves for that slot in this build. It reads and writes only through `SaveStore`, so it lives inside whatever `user://` the run has. `blob.gd` gains `_connect_customization()` and `_apply_equipment()` (reached by `/root/Customization` path), and touches attachments only when a slot's asset changes, so a hat-less blob is unchanged.
- **Preserving data (deviation approved by the owner 2026-12-08):** the section validator checks only the three containers, not each entry, so one odd entry from a newer game cannot set the whole inventory aside; odd entries are kept and judged when used. `grant` refuses (`BAD_DATA`) rather than overwrite a count it cannot read. Extra keys in the section are kept. A section with broken containers is still kept whole as `customization.unreadable` by `SaveStore`.
- **Refused saves (review fix, 2026-12-08):** `grant`, `equip` and `unequip` work on a copy and keep it only when `SaveStore` will write it: saving is enabled and `set_section()` accepts it. Otherwise they return `SAVE_REFUSED` and change nothing in memory, emit no `equipment_changed` and leave the file untouched. This covers a `customization` section written by a newer game version (read-only; other sections still save and it is written back unchanged), a whole save file from a newer schema (nothing read or written), a failed or blocked write, and no `SaveStore`. The C2 version ignored `set_section()`'s result, so these changes looked successful and were lost on the next launch.
- **C2b export:** every preset's `include_filter` lists `assets/customization/*.json`; `release/tools/release.py` `RUNTIME_DATA` makes `audio_export_filters()` keep it (also for generated Web, Linux and macOS presets) and `inspect_audio_pack()` now requires each customization JSON in the pack, byte-identical, recording `runtime_data_sha256`. `validate_package.gd` and `tests/workflow.ps1` check the filter; `tests/test_audio_export.py` covers missing and stale files.
- **Tests:** `customization_inventory` (90 checks, `fast`); scenarios `customization_restart` and `customization_newer_save` (newer section and newer schema through the autoload, across relaunches; steps take an optional `expect` result) (`fast`, 5 relaunches) with steps `own`, `wear`, `take_off` (restart fixtures only, since they are saved) and fields `owned`, `equipped`; synthetic save `tests/scenarios/saves/customization_future`.
- **Evidence (Windows, Godot 4.7.2):** `fast` (10 suites + 6 scenarios), `animation` (23, both renderers, hat-less renders byte-identical), `audio` (11), `release`, `fingerprints`, `python` and `workflow` pass; `customization_restart -Repeat 3` deterministic. Mutations caught: a stricter per-entry validator (scenario step 18), no blob connection (step 4), no `set_section` (suite), no availability check (suite). Throwaway `--export-pack` for Windows and Android passed the real `inspect_audio_pack()`: the three JSON files ship unchanged and nothing from `tests/` ships. Isolation probe: with a mismatched profile, `customization_inventory`, `scenario_runner` and `profile_guard` exit 1 and a seeded `save.json`/`save.json.tmp` stay untouched (only Godot's own `logs` folder appears).
- **Not verified:** a release (non-debug) build, where the placeholder hat must be unavailable and hidden (covered by the rule and a fake-catalog test, not by running a release template); macOS; Web and mobile persistence (manual release checks).

## C3 design: wardrobe panel (2026-12-08)

Implementation continued from Claude's WIP `29b9a9b` for PR #89. The developer launcher grants
the existing stock hat only in an isolated debug profile. The scenarios select the tiles through
real touch events and check equipped state across process restarts. Use
`pwsh -File tests/playtest.ps1 -Feature wardrobe` from this checkout to review the panel.

Status: **proposal awaiting owner UX approval. No code yet.** Base: `claude/customization-c2-design` at `b3ae769` (PR #87, C2 + review fix); this design needs C2 merged first. Direction from the owner: functionality and ease of use before original artwork, stock-first assets.

### Player-visible behavior

- A **Wardrobe** entry appears in the existing Settings panel (top-left `Settings` button, beside Volume and Orientation) **only when the player owns at least one wearable that is available in this build**. Today nothing grants items, so the shipped game looks exactly as it does now.
- Wardrobe shows one row per slot that has something to wear, in slot order (Head, Face, Neck, Back). Each row has a **None** tile first, then one tile per owned, available item: the item's own image as a thumbnail with its name underneath.
- **One tap wears.** The tile is marked as worn and the blob changes at once, visible behind the panel. Tapping **None** takes the slot's item off. Tapping the tile already worn does nothing. There is no Apply or Save button: every change is saved by `SaveStore` as now.
- **Back** returns to the Settings menu; the Settings button closes the panel as now. Taps on the panel never poke the blob; taps outside it still do.
- **Saves that can't change** (a `customization` section from a newer game, a save file from a newer version, a failed or blocked write): the tiles stay visible, but disabled, with one line: "Outfits can't be changed: this save is from a newer version." (or "...: saving is unavailable."). Nothing is changed or written.

### Stock-first assets (no new artwork)

| Element | Source |
|---|---|
| Panel, buttons, rows, scroll | Godot's built-in controls and the Settings panel's existing look: `PanelContainer`, `Button`, `ButtonGroup`, `HFlowContainer`, `ScrollContainer`; fallback font during development (AGENTS.md) |
| Item thumbnail | The item's own image through `asset_map.json` (`AssetCatalog.resolve(asset_id)`), scaled to fit; no separate icon art |
| "None" tile | Text only |
| Slot names and messages | Plain text in code; one place to translate later |
| Worn marker | Godot's pressed state of a toggle button in a `ButtonGroup` |

When C5 replaces a placeholder, the thumbnail changes with it, with no UI work.

### Data and code changes

- `items.json`: optional `"name"` per item (display text, for example `"Stock hat"`). Missing → the id with hyphens as spaces, capitalized. Ids and saves are unaffected.
- `save_store.gd`: one read-only query, `can_write(name) -> bool` (registered, not locked by a newer version, saving enabled). It does not change any state.
- `customization.gd`: `can_change() -> bool` (store present and `can_write(SECTION)`), `wardrobe() -> Array` (rows for the panel, derived from the existing pure rules), and `display_name(id)`. Inventory rules are unchanged.
- New `scripts/customization/wardrobe_menu.gd`: builds and refreshes the Wardrobe menu from `Customization`; calls only `equip` and `unequip`; knows nothing about files or saving.
- `audio_volume_controls.gd` (the Settings panel): a small public hook, `add_menu(title, menu, visible_when: Callable)`, so the Wardrobe menu plugs in using the panel's existing touch handling (`_menu_input`, `_consume_touch`) and navigation (`_show_menu`). Volume and Orientation are unchanged. This is the only change to existing UI code. It is a small refactor inside the approved task; the alternative is a separate Wardrobe HUD button, which needs new layout rules for portrait, landscape and safe areas.

### Pseudocode

```text
Customization.wardrobe():
    rows = []
    for slot in AssetCatalog.slots():                       # head, face, neck, back
        items = [id for id in data.owned if count(id) > 0
                 and catalog.item(id).kind == "wearable" and catalog.item(id).slot == slot
                 and is_available(id)]                      # unknown/unavailable: kept in save, not listed
        if items: rows.append({slot, items: sorted(items, by display_name), worn: visible_equipment()[slot] or ""})
    return rows

Settings panel: "Wardrobe" button visible iff Customization.wardrobe() is not empty (checked each time the panel opens)

WardrobeMenu.refresh():
    clear; locked = not Customization.can_change()
    if locked: add message line
    for row in Customization.wardrobe():
        add slot label; group = ButtonGroup
        add tile("None", pressed = row.worn == "", disabled = locked, on_tap = choose(row.slot, ""))
        for id in row.items:
            add tile(thumbnail(id), display_name(id), pressed = row.worn == id, disabled = locked, on_tap = choose(row.slot, id))
    add "Back"

WardrobeMenu.choose(slot, id):
    current = Customization.visible().get(slot)             # what the player sees
    if id == current_item(slot): return                     # same tile again, or None on an already empty slot
    result = id == "" ? Customization.unequip(slot) : Customization.equip(id)
    if result != OK: show message for result (SAVE_REFUSED → locked line)
    refresh()                                               # pressed state always mirrors saved state
```

"None" on a slot that already looks empty changes nothing. An item saved there that this build can't show (for example a newer-catalog item) is therefore never erased by a tap the player did not mean as "take it off".

```mermaid
flowchart TD
    S[Settings button] --> M{Owns an available wearable?}
    M -- no --> V[Volume / Orientation as today]
    M -- yes --> W[Wardrobe]
    W --> T{Tap a tile}
    T -- same as worn --> W
    T -- item --> E[Customization.equip]
    T -- None --> U[Customization.unequip]
    E & U --> R{Result}
    R -- OK --> B[Blob updates, SaveStore writes, tiles refresh]
    R -- SAVE_REFUSED --> L[Tiles disabled, message, nothing changes]
    B & L --> W
```

### Layout and ease of use

- Tiles 90 × 90 px with a 72 px thumbnail (touch targets well above the Settings buttons' 45 px), wrapping with `HFlowContainer` inside a `ScrollContainer` whose height is capped to the safe area, so 18+ items per slot or landscape still fit. The panel keeps the Settings width.
- The panel stays where `sound_hud_layout.gd` already places it (below the Settings button, or above it if there's no room), so the blob stays visible and every change is seen live.
- Every tile, including None, has a text label; "worn" uses the pressed state plus the label, not colour alone.
- Keyboard and mouse work through standard `Button` focus; touch uses the panel's existing release-inside activation, so a drag off a tile cancels.

### Tests

- New suite `wardrobe_menu` (`fast`): `wardrobe()` rows (unknown, unavailable, unowned and wrong-slot items left out; sort order; worn state), `can_write` and `can_change` for each refusal case and that the query changes nothing (no `_dirty`, no write), `display_name` fallback, the Wardrobe entry hidden when nothing is owned, and the menu's tiles mirroring state after OK and `SAVE_REFUSED`.
- Scenario runner: steps `settings` (open/close), `wardrobe_tap` (slot and item or `""`, sent as a real touch press and release on the tile) and fields `wardrobe_rows`, `wardrobe_locked`, `menu`. Scenarios: `wardrobe_wear` (own the hat via `own`, open, tap it, the blob wears it, no reaction from the tap, relaunch, still worn and shown pressed, None takes it off); `wardrobe_newer_save` (newer section and newer file fixtures: tiles disabled, message shown, taps change nothing).
- Rendered review board (`-Render`, both orientations, both renderers): Settings without Wardrobe (must match `main` captures), Wardrobe with the hat worn and not worn, and the locked state.
- Regression: with nothing owned, Settings, `behavior`, `fingerprints` and the `animation` tier are unchanged; mutation checks for "None erases a hidden item", "tap passes through to the blob" and "locked tiles still change data".

### Acceptance criteria

1. With nothing owned, the game and its Settings panel are unchanged (captures and fingerprints).
2. With the hat owned: Settings → Wardrobe → tap the hat; the blob wears it at once, the tile shows worn, and it is still worn after a relaunch. None takes it off, also across a relaunch.
3. Taps on the panel never poke the blob.
4. With a save the game can't change, nothing changes in memory, on screen or on disk, and the player sees why.
5. Unknown and unavailable saved items are never listed and never erased by the panel.
6. Works in portrait and landscape within the safe area on Windows; Android and iOS touch remain manual release checks.
7. No new artwork, unlock source, furniture or release.

### Out of scope

Unlocks and how items are earned (T02), furniture (C4), original artwork and thumbnails (C5), item counts, sorting/filtering, previews of unowned items, shops.

### Decisions for the owner (recommendation first)

1. **Entry point:** inside Settings as "Wardrobe" (recommended), or a separate HUD button.
2. **When it appears:** only once an available wearable is owned (recommended: the shipped game stays unchanged until unlocks exist), or always, with an empty-state message.
3. **Names:** optional `name` in `items.json` with the id as fallback (recommended), or ids only.
4. **Unavailable owned items:** hidden and kept (recommended), or shown disabled.
5. **Tile size:** 90 px tiles with 72 px thumbnails (recommended), or a text list with small icons.
6. **Reviewing before unlocks exist:** scenario captures and steps only (recommended), or also a debug-build-only launch flag that grants the placeholder items in the developer's own profile.

## C4 implementation for manual review

The approved first slice adds **Settings → Room** when the player owns available furniture.
Floor Left is the single active slot. Floor Right and Wall remain reserved. The stock
stool uses a viewport-relative floor anchor on a separate decorative layer. Nothing in
the room node handles blob input, movement, animation, or future activity rules.

An item tap validates ownership, type, slot, availability and count. Customization writes
the replacement into a copy of the existing `placed` map and submits it through SaveStore.
Once accepted, a placement notification refreshes the room. Empty only clears a visible
placement. Unknown values are preserved, and refusal leaves the view and data unchanged.

The combined launcher seeds the existing stock hat and stool in its isolated debug profile.
The stool hash matches the stock vault placeholder. It remains a test asset.

### C4 visual revision for manual review

Wardrobe and Furniture have separate bottom controls and open upward. The gear and speaker
remain at the top, with a crossed-out speaker when muted. The developer meter retains its
own space below the customization controls. The game title stays clear when customization opens.

The existing stool is sized against the blob's resting width and shares its orthographic
ground and shadow color. Its size cap on narrow screens, lateral position, artwork bounds,
foot anchor, and shadow dimensions are adjustable in `assets/customization/room_layout.json`.
The floor projection reuses the existing blob baseline and leaves movement and hit testing intact.

### C4 depth and prop fitting

The floor slot supplies the horizontal anchor. Each item defines its measured art region,
foot anchor in source pixels, size for its intended use, horizontal width cap, interaction offset
in room coordinates, and visual render order in `assets/customization/room_layout.json`.
The owner's annotated portrait reference defines a clear middle travel band between the red
lines. Room anchors sit in the green zone above or below it. The upper zone draws behind the
blob and reserves its center for a future window. The lower zone draws in front, including
when silhouettes overlap. Each shadow follows its prop's foot on the same orthographic room
projection. The smaller stock stool is sized as a seat in the lower zone. No window is drawn.
Furniture remains decorative, with no collision shapes, input handlers, or movement axis.
The interaction offset is reserved for the proposal below.

### Autonomous furniture activities (proposal)

**Visible behavior.** When the existing scheduler is ready for sleep, a suitable placed chair
or bed can provide an optional sleep location. A stool does not imply a sleep capability.
An activity depends on the furniture's purpose and the clips it supports. The blob approaches it on the current horizontal
movement plane, enters a supported pose, sleeps, then exits. With an empty room or no suitable
prop, the existing sleep behavior continues.

**Data and ownership.** A future activity definition references a furniture item ID, a capability
such as chair sleep or bed sleep, a local approach/pose offset, and optional clips for approach,
entry, activity and exit. Room placement remains the source of the target's position and uses
the existing saved map. Activity phase and target are transient. Do not add collision or save a
mid-animation state. Use stock furniture while testing the contract.

**Proposed control flow**

```text
at existing sleep eligibility:
    select a visible compatible placement with a reachable horizontal approach
    if no valid target: use the existing sleep path
    else: reserve the target for this attempt and approach on X
on horizontal arrival:
    if target still valid: enter -> activity -> exit -> normal scheduler
    else: clear activity and use existing sleep behavior
on player input:
    apply existing hit classification and reaction eligibility
    if a reaction is accepted: cancel activity and hand off from the current pose
on target removal, resize, timeout, or missing required pose:
    cancel the attempt safely and return to the scheduler
```

Use a stable slot ordering for equally suitable targets. An accepted poke during any phase
takes priority, cancels pending animation completion, and must not teleport, count twice,
or apply an extra annoyance change. A miss or blocked hit retains its existing consequences.
Revalidate the target before entry and at clip boundaries. Generation tokens can discard
stale completion callbacks so a canceled attempt cannot start sleeping later.

**Review gates.** Approve eligible furniture, the horizontal approach behavior, and the
interruption handoff before implementation. Test the no-furniture path against current sleep,
each phase with a real player poke, target removal or invalidation, and portrait and landscape
on both renderers. Verify no new movement axis, blocked path, or changed hit geometry.
