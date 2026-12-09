# Developer annoyance meter

Windows playtest-only proposal for visual and gameplay review. Show a simple horizontal bar in
the lower-left HUD with a margin in portrait and landscape. It ignores pointer and keyboard
input. The launcher requires an explicit switch, a debug build and an isolated profile.

The blob owns the existing 0–100 annoyance value and continues to update it through the existing
poke and decay logic. The meter reads that value each frame; it has no gameplay output and
writes no save data. Verify an increase from a poke, decay during idle, and both viewport layouts.
