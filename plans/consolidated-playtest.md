# Consolidated Windows playtest

For the [Our First Tune candidate](our-first-tune.md), start at normal speed. A major reveal holds play until you choose an action. Choose **Later** to stay with this checklist or follow the shortcut immediately. Each reward is already yours.

**Status:** Prepared December 11, 2026 for the owner's playtest of the integrated `main` (#107, #108, #109 and the close-view fix #111). Only the walkthrough and one launcher option were added; no gameplay changed. Shortened to about 18 minutes on December 11, 2026 at the owner's request, using `-TimeScale 3` for the waiting. M4, general animation transitions and further activities stay paused until the owner's playtest.

One fresh profile covers every player-facing system on the ordinary Windows route. That route is the one a player gets, with no developer flags, grants or overlays. The launcher only moves the save into `test-output/playtest/player/profile-walkthrough`, so your real save is never read or written. Rewards are earned the ordinary way; the walkthrough orders them so each one unlocks the next. Times are estimates.

## Launch

Run every command from the root of a checkout of `main` (a task worktree, not the canonical clone, because Godot rewrites import files), in PowerShell 7. The launcher uses the `godot` command, which must run Godot 4.7.2's **console** build (`Godot_v4.7.2-stable_win64_console.exe`). To give a path instead, pass `-Godot <path to the console build>`. The non-console build returns no exit code to PowerShell, so the launcher's import check fails with "Godot resource import failed" before the game opens.

The session is three launches of one profile, about 18 minutes in all:

| Part | Command | Speed | About |
|---|---|---|---|
| A | `pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName walkthrough -Fresh` | normal | 7 min |
| B | `pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName walkthrough -TimeScale 3` | 3× | 8 min |
| C | `pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName walkthrough -Orientation landscape` | normal | 3 min |

Close the window to end a part. Part A uses `-Fresh` once; B and C reopen the same save, which is also the persistence check. `-TimeScale 3` runs game time three times faster, so waits shrink: the first activity comes after about 6 s, the rest about every 9–15 s, and sleep after about 30 s of quiet. Movement and animations also run three times faster, and sound is not sped up. So Part B checks that things happen and get recorded. Judge sound, timing and feel in Parts A and C. To start over, run Part A again with a new `-ProfileName`.

## Part A: first visit, normal speed (about 7 minutes)

1. **Store.** Choose **Meet the blob**. The starter stool and bed and the optional Day Cap and Woven Mat arrive with move-in.
2. **Pokes and sound.** Turn sound on with the speaker button and set the volumes in **Settings**. Poke a few times, then a quick streak. Check the reaction variety, that the cardboard box blocks taps while the peek eyes accept them, and a background miss. Annoyance settles after about 3 s.
3. **Humming.** Follow the guide's **Watch for a hum**. Three little bobs record *Humming*. Choose **See discovery** to check the first Handbook entry, or **Choose a tune** to jump to step 6.
4. **Space and approach.** In **Handbook**, choose **Watch quietly** and leave it calm for about 3 s (*Personal Space*). Press **Closer**, wait for it to notice you, then **Closer** again: one distance per press. Read the captions.
5. **Petting.** It's now comfortable. While it's calm at a close step, press and rub across its body. Look for the warm floor glow when it invites, the rubbing pose, "Another rub?", or a visible refusal. Then press **Farther** back to the room.
6. **Duet.** Open **Activities** and ask for a tune. Answer with **● Low** / **▲ High** when the slot is outlined, playing at least one note, to earn *A Tune Together* and the **Side Table**. Then switch **Duet timing** to Untimed and try **Pass**, and end a second duet with **Stop**. If the blob offers **Trade a tune?** first, play that one.

## Part B: accelerated, 3× (about 8 minutes)

7. **The Big Stretch.** Leave it alone, awake, for about 20 s. A full stretch records *The Big Stretch* and earns the **Soft Scarf**.
8. **Wardrobe.** Put on the Day Cap and the Soft Scarf, glance at them while it moves, then take them off.
9. **Room and Arrange.** In **Room**, place the side table, stool and woven mat (no bed yet). Open **Arrange**:
   - drag one piece;
   - select another, choose **Position**, move it with the arrow keys and choose **Place here**;
   - start a second preview and press Escape: nothing changes.

   Choose **Done**.
10. **Activities.** Leave the room alone. The five routines depend on the layout, energy, preferences and opportunities. Seeing all five in one visit is not guaranteed. The first completion of each gets a note. A cancelled sole option can retry after the next wake.
    - *Tea Break* or *A Good Book* at the side table;
    - *Knit One* or *A Good Book* at the stool;
    - *A Little Snack* on the mat;
    - *Zoomies* anywhere.

    If one is slow to appear, remove the furniture it doesn't use (tap the tile in **Room**). Check off the five in **Handbook → Discoveries**.
11. **Interrupt.** Poke during an activity: the reaction plays and the prop is back at once, with no record. Opening a menu or pressing **Closer** also ends one.
12. **Sleep.** Place the bed and leave the room quiet. It gets drowsy, naps on the bed and wakes on its own (*Sleeping*, earns the **Nightcap**).
13. **Help.** **Help → Replay guide**: the hum step now offers **Invite a hum**.

## Part C: wide layout and persistence, normal speed (about 3 minutes)

14. **Everything kept.** Check that the furniture layout, the items (Side Table, Soft Scarf, Nightcap) and the Handbook sections (Discoveries, Preferences, Memories) are all as you left them. A familiar-tune offer may appear once. Activities opens separately from the dock.
15. **Watch one activity at normal speed.** Wait about 18 s for the first activity. This is the place to judge its feel and the wide layout's framing. Poke once to compare a reaction in landscape.

**Optional, if time allows:** turn on **Reduce menu motion** in Settings (no zoomies; the knitting ball doesn't roll); try a fresh profile with **Skip**; try the portrait closest view, where zoomies are not offered.

## What to note

Anything confusing without the captions; pacing in Parts A and C (waits that feel long or short at normal speed); poses or props that read poorly in either orientation; a reward or record that didn't arrive; anything that persisted wrongly after the relaunch. Part B is for coverage, not feel.

## Coverage and limits

- **Covered:** Store and guide, pokes and reactions, annoyance, sound and volumes, Humming, Personal Space, relationship (approach, camera steps, petting, refusal), duets (timed, untimed, request, stop), Stretch, Wardrobe, Room and Arrange, the five activities and their interruptions, sleep and the bed, Help replay, and persistence in both orientations. Optional: Reduce menu motion, Skip, and the closest view.
- **Not covered by this walkthrough:**
  - the procedural fallback renderer, which needs a developer profile (`tests/playtest.ps1 -Feature combined -Spatial -Fallback`);
  - packaged builds and devices;
  - the developer annoyance meter;
  - navigation overlay keys (developer profiles only).
- `-TimeScale` uses Godot's `--time-scale`. All gameplay timing runs on game time; the only wall-clock value in the scripts is the save timestamp.
