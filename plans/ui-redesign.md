# Cream and charcoal UI redesign

Owner-approved presentation milestone. The [concept board](../docs/art-references/ui-cream-charcoal-concept.png) defines the palette, room emphasis and card treatment. M4 and new gameplay are paused.

## Navigation and behavior

The room has one dock with Handbook, Activities, Wardrobe, Room, Settings and Help in that order. Keep the order in portrait and landscape. Show Activities when Humming enables the duet, and use the existing inventory gates for Wardrobe and Room. Preserve the mute shortcut. The menu title and its Back control stay above scrollable content. Arrange keeps the floor visible and uses the existing placement controls. Help owns instructions and tutorial replay. The Handbook keeps the discovery, preference and memory records. Owned items are illustrated in Wardrobe and Room. Store, contextual cues, Arrange, invitations and active duets share the theme.

Settings retains the five audio sliders and native orientation choices on supported mobile platforms. A windowed Windows source run can switch between portrait and landscape directly. Accessibility offers **Observe without HUD** and **Reduce menu motion**. **Show HUD** or Escape leaves observation. Observation leaves the actor and its ordinary reactions running. An invitation is visible after restoring the HUD if it is still active.

## Implementation

The shared menu panel in `scripts/audio_volume_controls.gd` already owns touch routing and ensures only one page is visible. Keep that panel and build the navigation and presentation in the HUD. Reuse the same discovery actions, inventory operations and companion state. Do not change scene-space layout, actor clocks, progression or SaveStore.

```text
feature available -> show its dock entry in the fixed order
open menu -> existing router selects one page -> shared header, theme and fade
close menu -> restore focus to the opening control
observation -> dismiss any menu, hide HUD presentation -> restore from one control
earned discovery -> show illustrated receipt from the current save
```

## Acceptance

Inspect the room, the Store and guide, all six menus, Arrange, invitations and the duet in the actual Windows game. Check both orientations, keyboard dismissal and focus, pointer placement, a muted first discovery, an earned or previously saved item, and retry, reply and replay in the returning flow. Confirm feature gates in a fresh profile and verify cross-launch progress.

## Combined Windows playtest

Run from the repository checkout.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature handbook -Spatial -Fresh -ProfileName ui-review-portrait -Orientation portrait
pwsh -NoProfile -File tests/playtest.ps1 -Feature handbook -Spatial -ProfileName ui-review-portrait -Orientation landscape
```

The first command starts with a fresh Store visit. Use a different profile name for another fresh visit. The second command resumes the same save in landscape. The existing isolated launcher supplies stock test clothes and furniture. Humming unlocks Activities and Sleeping earns the Nightcap.

Open each available page directly from the dock. Use the Humming guide, check the Handbook, and choose a duet in Activities. Equip an item in Wardrobe. In Room, choose a piece and begin dragging on the floor. In Settings, switch the window orientation and then test observation. In Help, replay the guide and confirm saved discoveries remain available.

See the [rendered screen gallery](../docs/art-references/ui-redesign/README.md).

## Verification record

Rendered Windows playtesting covered fresh Store visits in both orientations, a muted Humming discovery and its Activities unlock, the independent menus, guide replay, observation, a saved bed drop, and a naturally earned and equipped Nightcap. The blob stayed asleep on the mattress during a live portrait-to-landscape switch. A separate landscape launch restored the same discoveries, wardrobe and bed placement. Godot runtime logs were clean in both orientations.

Windows fast checks passed 14 Godot suites and 12 scenarios. Focused discovery, companion and Handbook runs passed, including timed and untimed replies, accepted-poke interruption, narrow layout, observation and save recovery. Audio and orientation fixtures and both room placement restart scenarios passed. Native touch events were exercised by the Godot tests. Physical touch, assistive technology, exported builds and macOS remain outside this review.
