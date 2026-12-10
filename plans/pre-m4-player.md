# Ordinary Windows player playtest

**Status:** Owner approved Windows x86-64 as the initial source-run platform and approved ordinary activation, one unplaced starter bed and stool, a non-drag Arrange path and stock-first asset review. Review candidate for the functional playtest.

## Player experience

The Windows source launch opens the current Store introduction and the approved room, discovery, wardrobe, companion and relationship features. Returning players retain their purchase-free starter inventory, room and progress. Sleeping awards one wearable Nightcap as before. Arrange supports mouse and touch dragging and a keyboard-selectable placement preview. The companion moves on its own. Debug movement and content controls remain confined to developer profiles.

At baseline `cb450cf`, [blob startup](../scripts/blob.gd) activates spatial, discovery, companion and introduction components from developer flags. Movement polling and hotkeys are coupled to the spatial controller. [Customization](../scripts/customization/customization.gd) makes the Nightcap unavailable outside the discovery fixture and seeds prototype inventory from isolated developer profiles. The native SaveStore single-writer adapter is supported for Windows x86-64 source runs.

## Implementation contract

```text
load and lock the profile using SaveStore
if supported Windows source launch, no isolated developer profile, and player assets resolve:
    enable the approved room, discovery, companion, introduction and relationship
    register the existing save sections
    after choosing Meet or Skip, or on a returning profile, commit missing starter ownership together
    keep all diagnostic inputs, overlays and grants out of this route
else:
    use the existing platform behavior and isolated developer flags
on placement:
    move a single preview with pointer or keyboard and use the same validation
    commit only a confirmed valid preview
    preserve the old placement and occupant on cancellation
```

The same stable item IDs remain in use. Existing ownership acts as the durable once-only record. A read-only, newer or busy profile cannot write a starter grant or discovery reward. Asset readiness requires all three licensed player items to resolve before the new startup route becomes available. Keep floor rest, consent, annoyance, current timing and both renderers. Store, wardrobe and Help availability retain their ownership and progress rules. Keep save version, section migrations and export presets as-is.

## Windows launch

From this checkout, run with the installed Godot 4.7.2 console executable.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName review -Fresh -Orientation portrait -Godot <path-to-godot-console>
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName review -Orientation landscape -Godot <path-to-godot-console>
```

The launcher changes only the save location and initial window size on the ordinary game route. Choose a new profile name for another first visit. Room opens Arrange. Select furniture and choose **Position**, move the preview with the arrow keys or a tap, then choose **Place here**. Escape cancels the current preview. Dragging remains available.

## Acceptance

- Open from Windows source with no game arguments and a clean profile. Check Store, Handbook, starter furniture, one earned Nightcap, relationship, both duet modes and Help replay. Check the default perspective and no diagnostic keys, grants, meter, or overlay even when developer arguments are supplied outside their profile.
- In both orientations, move or place items using keyboard and pointer, cancel a preview without changing the room, reject blocked drops, and verify no unintended poke. Carry the approved occupancy, collision and occupied-bed behavior forward.
- Verify retained ownership and layout after separate launches, single-writer recovery and atomic discovery rewards. Existing tests retain their isolated fixture behavior.
- The source-run candidate uses reviewable stock assets. Approval of final fit and packaged platform verification are separate from this functional check.

## Verification

Windows fast passed 14 suites and 12 scenarios. Separate Godot processes passed contention, forced termination, temporary recovery and migration checks. The ordinary route exercised portrait Store and keyboard/tap Arrange, muted discoveries, mattress sleep and the Nightcap, landscape persistence and cancelled repositioning. The existing companion and relationship fixtures also passed through ordinary startup. Stock visuals are available in the [rendered gallery](../docs/art-references/player-playtest/README.md). An uncoached playtest, physical touch and assistive technology, and packaged desktop behavior remain unverified.
