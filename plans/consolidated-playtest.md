# Consolidated Windows playtest

**Status:** Prepared December 11, 2026 for the owner's playtest of `main` at `34d5aea` (after #107, #108 and #109). Only the walkthrough and one launcher option were added; no gameplay changed. M4, general animation transitions and further activities stay paused.

One fresh profile covers every player-facing system on the ordinary Windows route. That route is the one a player gets, with no developer flags, grants or overlays. The launcher only moves the save into `test-output/playtest/player/profile-walkthrough`, so your real save is never read or written. Rewards are earned the ordinary way; the walkthrough orders them so each one unlocks the next. Times are estimates.

## Launch

From a checkout of `main`, in PowerShell 7:

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName walkthrough -Fresh
```

The launcher uses the `godot` command, which must run Godot 4.7.2's **console** build (`Godot_v4.7.2-stable_win64_console.exe`). To give a path instead, pass `-Godot <path to the console build>`. The non-console build returns no exit code to PowerShell, so the launcher's import check fails with "Godot resource import failed" before the game opens.

- **Relaunch the same profile:** omit `-Fresh`. Quitting and relaunching is also the persistence check.
- **Fast waiting:** add `-TimeScale 3`. Game time runs three times faster, which is useful for sleep and the pauses between activities. Sound stays at normal speed, so don't use it for duets or for judging feel.
- **Wide layout:** add `-Orientation landscape`.

## Walkthrough (about 35 minutes)

### 1. First visit, normal speed (about 5 minutes)

1. **Store.** The Blob Store card appears. Choose **Meet the blob** for the guided hint. (Use **Skip** on a second fresh profile to compare.) The starter stool and bed and the optional Day Cap and Woven Mat arrive with move-in.
2. **Pokes.** Poke the blob a few times: single pokes, a quick streak, then a pause. Check the reaction variety (Recoil, Puffer-huff, Box, Jump, Run and others), the cardboard box blocking touches while the peek eyes accept them, and a miss on the background. Annoyance calms down after about 3 s.
3. **Sound.** Sound is off on a fresh profile. Turn it on with the speaker button, open the volume menu, and try the five sliders. Leave sound at your preferred level.
4. **Humming.** Follow the guide's **Watch for a hum**, or open **Handbook** and choose it there. Three little bobs record *Humming*. Open the note.

### 2. Getting to know it (about 6 minutes)

5. **Approach and space.** Press **Closer** once and give it a moment to notice you. Then press **Closer** again: one distinct distance per press. Escape cancels an approach in progress but keeps the view; **Farther** steps back out to the whole room. Read the captions, which explain each state. In the **Handbook**, choose **Watch quietly** and leave it calm for about 3 s to record *Personal Space*.
6. **Duet and Side Table.** Open **Activities** (it appears once the hum is known) and ask for **Up and Back** or **Step Up**. Use **● Low** and **▲ High** when the reply slot is outlined; play at least one note. Finishing records *A Tune Together* and earns the **Side Table**. If the blob offers **Trade a tune?** on its own first, play that one instead. Also switch **Duet timing** to Untimed and use **Pass**; answer an offer with **Later**; end one with **Stop**.
7. **Petting.** Once it is comfortable, which happens after an approach plus giving it space or a shared tune, approach gently while it's calm and let it choose. Look for the warm floor glow of an invitation, the rubbing pose, an invitation to one more, or a visible refusal. It may also welcome you on its own after about 27 s in the room.
8. **The Big Stretch.** Leave it alone for a minute while it's awake. A full, visible stretch records *The Big Stretch* and earns the **Soft Scarf**. Other idles (yawn, microsleep, fighting sleep) may appear on the way.

### 3. Room and wardrobe (about 5 minutes)

9. **Wardrobe.** Put on the Day Cap, then the Soft Scarf. Check both on the blob while it moves, then take them off.
10. **Room.** Open **Room** and tap tiles to place the stool, bed, side table and woven mat. Open **Arrange**:
    - drag a piece;
    - select one, choose **Position**, move it with the arrow keys and **Place here**;
    - press Escape during a preview, and the room must stay unchanged;
    - try an invalid drop.

    Choose **Done**. The blob should route around furniture, walk over the mat, and treat the side table as solid.

### 4. The five autonomous activities (about 12 minutes; optionally `-TimeScale 2`)

Activities start only while the blob is awake, calm, free and in full view. The first comes about 18 s after the room settles, then one every 27–45 s; never the same one twice in a row. Each one's Handbook entry is recorded the first time you see it through. Stage the furniture to choose which ones can happen:

11. **Woven mat only** (tap the other tiles off). *A Little Snack*: it settles on the mat, takes three bites with crumbs landing on the mat, chews, wiggles, and the biscuit returns to the plate. Zoomies can come in between: a crouch, fast laps with speed lines, a landing and panting.
12. **Side table only.** *Tea Break*: it lifts the cup off the saucer, blows twice (the steam bends), takes two sips with closed eyes, sighs, puts the cup back; the steam is thin for a few seconds. *A Good Book* can come up here too: the book is lifted, the eyes scan, the pages turn.
13. **Stool only.** *Knit One*: it takes the needles from the yarn ball by the stool, knits while a swatch grows, watches the ball roll away, and the ball rolls home. *A Good Book* is also possible from the stool's seat.
14. **Interrupt one.** Poke mid-activity (the reaction plays and the prop is back at once). Open a menu, or press **Closer**: each ends it with no Handbook record.
15. **Optional checks:**
    - **Reduce menu motion** (Settings): no zoomies, and the knitting ball doesn't roll.
    - **Closest view:** zoomies are not offered there.

### 5. Rest and persistence (about 5 minutes; `-TimeScale 3` helps)

16. **Sleep.** Place the bed and leave the room quiet. After the drowsy cues it naps for about 18 s on the floor or the mattress and wakes on its own. The first full sleep records *Sleeping* and earns the **Nightcap**. At normal speed this takes 81–99 s of quiet; at `-TimeScale 3` it takes about half a minute.
17. **Help.** Choose **Replay guide** under **Help**. The hum step now offers **Invite a hum**.
18. **Relaunch.** Quit, then relaunch without `-Fresh` and with `-Orientation landscape`. Check that the furniture layout, worn items, Handbook entries (Discoveries, Activities, Preferences, Items, Memories), the side table, scarf and Nightcap, and the remembered tune are all kept. A familiar-tune offer can appear once. Repeat a couple of steps in the wide layout.

## What to note

Anything confusing without the captions; pacing (waits that feel long or short at normal speed); poses or props that read poorly in either orientation; a reward or record that didn't arrive; anything that persisted wrongly after the relaunch. Sound and how the activities feel can only be judged at normal speed.

## Coverage and limits

- **Covered:** Store and guide, pokes and reactions, annoyance, sound and volumes, Humming, Personal Space, relationship (approach, camera steps, petting, welcome, refusal), duets (timed, untimed, offer, request, preference), Stretch, Wardrobe, Room and Arrange, the five activities and their interruptions, Reduce menu motion, sleep and the bed, Help replay, and persistence in both orientations.
- **Not covered by this walkthrough:**
  - the procedural fallback renderer, which needs a developer profile (`tests/playtest.ps1 -Feature combined -Spatial -Fallback`);
  - packaged builds and devices;
  - the developer annoyance meter;
  - navigation overlay keys (developer profiles only).
- `-TimeScale` uses Godot's `--time-scale`. All gameplay timing runs on game time; the only wall-clock value in the scripts is the save timestamp.
