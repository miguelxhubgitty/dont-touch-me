# M3 Blob Store and Handbook playtest

For the redesigned menu locations and current screenshots, see the [UI review playtest](ui-redesign.md#combined-windows-playtest). The steps below describe the original M3 review layout.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature handbook -Spatial -Fresh -ProfileName m3-review -Orientation portrait
```

Use `-Orientation landscape` to try the wide layout. Omit `-Fresh` to reopen the same profile. To try the Store from the beginning in each orientation, use a different fresh profile name. The spatial launch includes M2, the existing room test furniture, wardrobe, and developer controls.

1. On the Blob Store card, choose **Meet the blob** for the room hint or **Skip** to go straight to the room.
2. Choose **Watch for a hum** and watch for three little bobs with sound off. The ordinary T02 observation saves Humming and makes the new entry easy to open. Personal Space and Sleeping also satisfy the first-discovery goal.
3. Open **Help**, choose **Replay guide**, and try the same flow again. A previously recorded Humming entry offers **Invite a hum**. Completing the repeat points to the saved note.
4. Open the Handbook and check **Discoveries**, **Activities**, **Preferences**, **Items**, and **Memories**. Press Escape or **Back to room** to close the panel. Open Wardrobe or Furniture from the corresponding owned items.
5. Leave the first discovery result pending and open Arrange from a Furniture tile. The editor displays its placement controls on their own. Choose **Done** to return to the pending result. Open the note or dismiss the result to let the blob offer a duet when it is next available.
6. In a timed duet, watch the highlighted reply slot and use **Low** or **High**. **Pass** is available in untimed mode. If the blob declines a new request, the room message gives a cue about when to ask again.

The Store is a text card. The Handbook reads the existing T02, M2 and customization records. The first-visit choice is stored with discoveries, and a replay is temporary. The scene uses the existing room, animations, controls, and fallback font.

The focused checks exercise a fresh muted visit, menu keyboard and pointer input, an alternate first discovery, skip and guided restart, replay with real T02/M2 data, and opening Help on a newer save. Uncoached comprehension, assistive-technology support on target devices, and final artwork remain review items.
