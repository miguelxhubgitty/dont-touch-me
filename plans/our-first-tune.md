# Our First Tune

Owner approved the three batches and the interrupted routine retry on 11 December 2026. Windows player path. M4 stays on hold.

**Review candidate** · [Reliability changes](https://github.com/miguelxhubgitty/dont-touch-me/commit/7ad842e) and [player loop](https://github.com/miguelxhubgitty/dont-touch-me/commit/e6457076819a51147f609c1eebbe5c31291ff589). No release.

## Try it

Run `pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName FirstTune -Orientation portrait -Fresh` from this branch. Keep the named profile and omit `-Fresh` for a landscape restart with `-Orientation landscape`. The fresh option refuses to overwrite a named profile. Choose a new name for each new two-visit test.

Follow the first objective. Sound starts muted. Enable it before the hum to hear the reward cue. The three quiet bobs lead to Activities. Finish three rounds with at least one accepted reply. Try Place now or use Later and return through the Handbook. A successful placement gives the companion another activity option.

## Player experience and baseline

A new player should see why a hum is worth watching. The existing guide in onboarding.gd stops at the first observation. Discovery.record sends a short notice even when the HUD is hidden. ExpandedHandbook.open_section scrolls before final layout. RoomActivities reserves a hidden welcome and excludes the last attempt even after cancellation. Preserve normal availability, refusals, observation, rest, timed and untimed duet scoring and atomic saves.

## Sequence

    if a welcome cannot appear, let ordinary routines compete
    on interruption, keep the cooldown and prefer any different eligible routine
    after waking, allow an interrupted sole option again
    never use that exception for a completed routine

    derive the two musical stamps from saved Humming and A Tune Together
    offer the existing watch or tune picker, allow dismissal and replay
    commit each new note with its pending flag, reward and any shared memory
    on failure show the save error without success effects
    at a safe visible moment, combine firsts and items in one animated reveal
    hold room time and interaction until an explicit choice
    acknowledge the result separately, then open the book, equip or arrange on request
    restore unseen results across visits without granting again

## Checks

Verify the visible first entry and passive cards, hidden observation, cancelled and completed routine scheduling, both renderers, normal and alternate discovery orders, input isolation, focus and resizing, muted and reduced-motion feedback, immediate use and deferral, and a separate process with the saved profile. Judge the pacing and the clarity of the earned object through rendered play. No timer changes or forced social interactions.

## Verification

Windows Godot 4.7.2 passed fast (14 suites and 12 scenarios) and tests/check_discovery.py, including both activity renderers and separate launches. Manual mouse play verified the muted portrait introduction, three-round untimed duet, immediate placement, restored landscape table, Soft Scarf wear action and remembered tune. A final sound-enabled landscape visit opened the earned note in view and exited cleanly. A rendered fixture captured the four unlocks and exercised the sparkle onset at 90 fine intervals. Tests use their own profiles. Physical devices, final mix, individual player enjoyment and voluntary returns remain open.
