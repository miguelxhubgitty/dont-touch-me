# T02 discovery playtest

Implemented on the review branch. The first visit records three observations in the Handbook. A completed Humming idle unlocks a repeatable invitation, visible sleep earns one Nightcap, and giving the blob space reveals a permanent field note. Using the handbook is optional. The playtest begins muted.

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature discovery -Fresh -ProfileName first-visit -Orientation portrait
```

- **Humming**. Choose **Watch for a hum** and watch the blob finish all three bobs. Afterward, **Invite a hum** uses the next eligible idle slot. A sleeping or reacting blob can decline.
- **Personal Space**. Choose **Watch quietly** and wait three seconds. The same entry can be earned by letting the blob settle after one accepted poke.
- **Sleeping**. Leave the room visible and wait for the blob to fall asleep. After 0.9 seconds of visible sleep, open **View in Wardrobe** from the handbook and choose the Nightcap under Head. This is a temporary reuse of the existing wearable image and fit.

To return to the same profile, omit `-Fresh`. Use `-Orientation landscape` to try the wide layout. For a separate room with the developer movement and furniture controls, pass `-Feature combined -Spatial -Discovery` and a different profile name. That mode keeps its stock test grants and still requires the player to earn the Nightcap.

The launcher refreshes Godot imports before opening the window, including when the checkout already has a cache. The Handbook button is available at startup in portrait and landscape.

The review gate requires an isolated Godot debug source run with the native profile lock. The existing desktop export, Web and mobile verification gates still apply before durable rewards can be enabled in shipped builds.

`scripts/discovery.gd` observes existing gameplay. `scripts/save_store.gd::commit_sections` validates the staged data, writes a single recoverable envelope and updates live state after promotion. `tests/check_discovery.py` covers the first visit, read-only and stale saves, interrupted promotion and a separate-process relaunch.
