# M2 companion playtest

The isolated playtest adds a rest cycle, a shared duet and a remembered tune preference to the existing room and Handbook.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature companion -Spatial -Fresh -ProfileName m2-review -Orientation portrait
```

Omit `-Fresh` to reopen the same profile. Use `-Orientation landscape` for the wide layout. With `-Spatial`, this playtest includes the existing wardrobe and room prototypes, stock test grants, movement controls and annoyance meter. Leave out `-Spatial` for a floor-only visit without test grants. The Nightcap still comes from watching the blob sleep.

1. Open **Handbook** and choose **Watch for a hum**. Wait for the full solo hum.
2. Leave the room visible and give the blob time to offer **Trade a tune?**. Accept with **Play**, or choose **Later**. The tune buttons in the Handbook let you ask the blob directly once it has settled. **Maybe later** means you can ask again after it is free.
3. Listen to the three cues and use **Low** and **High** when the responding slot is outlined. **Stop** or Escape returns to the room. The Handbook also lets you switch to **Untimed** for this visit. Take as long as you like for each reply and use **Pass** to finish a round with fewer notes. All cues work with sound off.
4. Finish two duets with the same tune you chose in the Handbook. Look for the remembered duet and preferred tune, then reopen the profile. A completed duet needs at least one reply to be remembered.
5. Leave the room visible for a natural nap and wake. A quiet fresh visit becomes eligible for sleep after 81–99 seconds. The blob sleeps for 18 seconds once settled. Add the test bed through Furniture to compare floor and mattress sleep.

Rest, invitation and beat timing defaults are in `scripts/companion_timing.gd`. The two provisional synthesized tones use the existing CharacterSFX volume and mute behavior. The HUD uses the existing controls, font, and shared blob poses.

The checks cover natural floor and bed wake, inherited T02 progression, both duet modes, input interruptions, learned preferences, real process relaunch, stale-save refusal and developer isolation. The feel of the sleep pacing, final sound choices and uncoached player comprehension remain review items.
