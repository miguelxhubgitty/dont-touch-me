# Room and companion content pass

**Status:** Owner approved the content pass after integrating #104. The baseline is main at `01bfc1b`. This is a Windows source playtest candidate for owner review.

## Player experience

Move-in adds an optional daytime cap and woven mat. A complete, visible Stretch earns a scarf. Completing a duet with at least one reply earns a side table. The Handbook records both and points to the existing Room or Wardrobe. A returning blob can offer a familiar tune once through its ordinary invitation rules. It still decides when to wander, rest, refuse or offer affection.

[The spatial controller](../scripts/spatial_movement.gd) owns existing path and rest behavior. [Discovery](../scripts/discovery.gd) records scene events and already saves the Sleeping reward with inventory. [Companion](../scripts/companion.gd) commits the tune and explicit choices at the end of a complete exchange. [Room data](../assets/customization/room_layout.json) defines furniture footprint, art and anchors. [The current diagnostic tests](pre-m4-player.md) cover the baseline.

## Implementation sketch

```text
move in: grant missing starter items using existing inventory and profile checks
visible full Stretch: atomically commit note and scarf
completed duet with a reply: atomically commit memory, first note and side table
previous verified duet memory: catch up the new note and reward once on room startup
first eligible later offer: use the saved tune or learned preference with a familiar cue
requested humming: defer starting an independent walk while request or performance is active
mat: validate entire placement and draw on the floor, omit it from navigation obstacles
```

Leaving the room, poking or changing activity interrupts observations as before. A refused write publishes neither receipt nor item. The older explicit-choice history remains the source of the preferred tune. Pending or silent duets leave no reward. The mat can sit under furniture under the same floor and HUD rules. The window is passive art. Changes to visual and sound cues preserve timing, hit areas, bed behavior and consent.

## Windows playtest

Run from this checkout with Godot 4.7.2 and the existing isolated normal-player launcher.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName content-review -Fresh -Orientation portrait -Godot <path-to-godot-console>
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName content-review -Orientation landscape -Godot <path-to-godot-console>
```

Meet the blob or skip the Store. Wardrobe and Room expose the move-in cap and mat. Look for a full Stretch during quiet play. After Humming, accept or invite a duet and respond at least once before it finishes. The Handbook records the two awards and links to the inventory menus. Reopen the same profile for a chance to see the familiar-tune cue when the blob initiates.

See the [combined visual review](../docs/art-references/pre-m4-content/README.md).

## Acceptance

- Verify two new one-time earned items, legacy saves, refusal/interruptions, restart and old duet catch-up. Verify onboarding and a requested hum when the old opening walk would have interrupted it.
- Verify ordinary portrait and landscape, cap and scarf through both renderers, mat placement and passable navigation, side-table blocking, room continuity and a remembered offer. Verify muted content.
- Inspect a single gallery of the furniture, clothes, room and reward states before owner playtest. Keep M4 paused.

## Verification

Windows fast passed 14 Godot suites and 12 scenarios. Targeted checks passed for Stretch and reaction render edges, attachment behavior, mute and audio shutdown. The ordinary-player and legacy-profile fixtures covered a first hum with an imminent walk, interrupted and completed Stretch, both duet variants, declined and remembered offers, mat navigation and solid furniture, durable awards and crash recovery. The Windows render checks cover both orientations and both outfit rendering paths. The visual fit, subjective sound balance and uncoached play remain owner-review items.
