# Audio pass: purchased sound for the room

**Status:** Requested by the owner on December 12, 2026 ("Conduct a comprehensive audio development
pass … using our purchased sound libraries … Implement in a separate draft PR … Do not change gameplay
mechanics or progression. Do not merge."). Proposed and implemented together in draft
[PR #115](https://github.com/miguelxhubgitty/dont-touch-me/pull/115) (`claude/audio-pass`, first commit `1bcd2e6`) for review; **not approved, not merged**. Sound choices, levels and the
licensed-file approach below are proposals for the owner to judge by ear. M4 stays paused.

Inventory, audit and per-interaction mapping: [audio/COVERAGE.md](../audio/COVERAGE.md).
Provenance and licence: [audio/LICENSED_AUDIO.md](../audio/LICENSED_AUDIO.md).

## Player-visible behavior

Nothing changes until the player turns sound on (a fresh profile still starts muted). With sound on
and the purchased files installed:

- **Touching the blob** gives one of six soft bubble clicks instead of the same click every time.
  Jump landings use five soft carpet landings.
- **The blob's own life is audible, quietly:** soft footfalls as it hops across the floor; a
  whoosh, quick padding and a landing for zoomies; a page lift, two page turns and a book close
  when reading; cup, two soft blows and two sips for tea; crunchy bites and chewing for a snack;
  needle clicks and a yarn-ball roll for knitting; a soft settle into bed; a small stir when it
  wakes by itself.
- **Petting:** a soft bubble with each stroke, a small heart when a petting moment ends well, and
  a soft whoosh when the blob turns away from a rub.
- **Menus and the room:** a click for buttons, on/off clicks for toggles, ticks on the volume
  sliders, open/close for the menu, a page for the Handbook, equip/unequip in the wardrobe, a
  placement sound for furniture, a chime for notices and a warm jingle for a new discovery. One
  interface sound plays per frame: a button that opens a menu is heard as the menu opening.
- **Ambience and music:** a very quiet fireplace room tone starts about 2 seconds after sound comes
  on. After 9 seconds a calm lo-fi or café loop (melody-free "calm" versions) plays once, then
  silence for 36–72 seconds before the next. Music fades out while the blob hums or sings the
  duet, and dips while it sleeps, as does the ambience.

All of it follows the existing mute button and the five saved volume sliders (User SFX, Character
SFX, Character Voice, Environment, Music). Without the purchased files (CI, a fresh clone, the
current web build) the game sounds exactly as it does on `main`.

## Current behavior (main at `838aa4c`)

- [`AudioManager`](../scripts/audio_manager.gd) plays the event map
  [`audio/blob_events.json`](blob_events.json): 50 events, 35 enabled, three single-voice roles with
  rate limits. All 17 `*.contact` events share one generated click (±3% pitch, ±0.6 dB).
- Only four call sites exist: [`blob.gd`](../scripts/blob.gd) plays `user.game_start`,
  `user.tap_miss`, `jump.land`, `sleep.enter` and the stretch/humming idle voices; reactions play
  through `begin_reaction`/`advance_reaction`. [`companion.gd`](../scripts/companion.gd)
  synthesizes the duet tones.
- No sound for walking, zoomies, petting, reading, tea, snacks, knitting, beds, furniture,
  wardrobe, menus, the Handbook, notices or discoveries. The Environment and Music buses and
  sliders exist with nothing on them.

## Design

1. **Purchased files stay out of Git** (public repository; the licences forbid redistribution as
   assets). [`tools/audio/import_licensed_audio.py`](../tools/audio/import_licensed_audio.py)
   verifies each archive's SHA-256 and writes the files listed in
   [`tools/audio/licensed_audio.json`](../tools/audio/licensed_audio.json) to the gitignored
   `audio/licensed/`. Every licensed path in the game is optional.
2. **Existing events gain optional `takes`.** `AudioManager` loads the takes that exist; when a cue
   has any, it plays a random one (never the same twice running) at the cue's own level, role and
   rate limit. Otherwise it plays `stream` exactly as before.
3. **A new observer, [`RoomSound`](../scripts/room_sound.gd)**, is added by `blob.gd` beside the
   audio manager. It reads game state each frame and listens to existing signals; it changes no
   gameplay state and never touches the gameplay RNG. Its bank is
   [`audio/room_sounds.json`](room_sounds.json): 35 events, one ambience and one music list.
4. No edits to the files Codex's draft PR #113 (*Our First Tune*) changes beyond three lines at the
   end of `blob.gd._ready()`, away from #113's hunks. `reward.reveal` and `achievement` are bank
   events with no caller yet: #113's reward reveal can call `room_sound.queue_ui("reward.reveal")`
   once both land.

## Pseudocode

```text
RoomSound.setup(blob, audio_manager):
    if the bank file is absent (exports): stay silent
    for each bank event: load the takes that exist under audio/licensed/
    list (do not load) the ambience and music takes that exist
    create 4 CharacterSFX and 2 UserSFX players, one ambience and one music player
    watch gui_input of every BaseButton and value_changed of every Slider, now and as added
    listen to Customization.equipment_changed and placement_changed

audible = not muted and focused and in tree and not paused

each frame:
    if not audible: stop everything (one-shots and loops); forget pending UI; keep tracking state
    else:
        start ambience 1.8 s after becoming audible (looping), fade it to its level (−4.5 dB asleep)
        when the music timer is due and the blob is not humming or in the duet:
            play a calm track once, never the previous one; fade in 3.6 s
        while humming or the duet runs: fade music out (1.8 s) and stop it, timer restarts
        when a track ends: next one in 36–72 s
        observe:
            walking and the hop height fell from >= 0.5 to <= 0.15 of HOP_HEIGHT → walk.step
            activity phase entered or a timed beat crossed (read pages at 1.8/3.6 s,
                tea puffs at 0.27/1.08 s, sips at 0 and 1.35 s, a stitch every 0.45 s,
                the yarn roll at 2.7 s when it rolls, a dash step every 0.18 s) → that event
            bed activity entered ENTRY → bed.enter
            relationship PET: each 90 px of stroke → pet.stroke; PET → MORE/AFTER with
                contact completed → pet.happy; refusal starts → pet.refuse
            idle stage left ASLEEP with no reaction playing → wake.stir
            menu panel shown/hidden, Handbook shown, discovery receipts grew,
                a notice was added (not with a discovery) → queued UI event
        play the highest-priority queued UI event, if any

button gui_input: left release or touch release inside it, or ui_accept → queue click/toggle
slider value_changed → queue slider tick
equipment_changed: a slot gained or changed → equip, one lost → unequip (after 1.8 s settle)
placement_changed not preceded by equipment_changed → furniture.place (after 1.8 s settle)

play(event):
    silent if not audible, no takes, inside its cooldown, or (character sounds) 3 already
    played in the last 0.45 s
    pick a random take, not the last one; pitch ± the event's spread; level ± 1 dB
    use a free player on the event's bus, or the one furthest through its sound
```

## Balance

- The purchased takes are normalised about 8 dB above the existing candidates (mean −16 dB
  against −24 dB). Bank levels put the blob's activity foley around 8–14 dB under the existing
  touch cues, footsteps and stitches lowest, interface sounds level with the existing touch
  click, jingles a little above.
- Variation: 2–9 takes per event, no immediate repeats, ±2–9% pitch, ±1 dB.
- Repetition limits: per-event cooldowns (54 ms for clicks up to 1.8 s for jingles and the
  heart), at most three character sounds in 0.45 s, one interface sound per frame.
- Music plays once per track with long silences, and steps aside for the blob's own melodies.

## Edge cases

- Fresh profile: muted by default, so nothing plays until the player turns sound on.
- Mute, focus loss and pause stop every one-shot and loop. Unmuting restarts the ambience after
  1.8 s and the music timer after 9 s.
- Volume sliders at 0 mute their bus as before. Changing a slider plays a tick on User SFX, so a
  User SFX slider at 0 is silent.
- Exported builds: the bank and licensed files are not exported (export filters); the layer stays
  silent and the event map uses its own streams. Shipping needs release review (see
  LICENSED_AUDIO.md).
- Setup emissions (move-in items, restored layouts) during the first 1.8 s are not heard.
- A take file that fails to load is skipped; an event without takes is silent, never an error.
- Disabled buttons, and releases outside the button, are silent. `pressed` connections are never
  added (the privacy tests check the hidden desktop button stays disconnected).
- Touch-woken blobs keep their reaction sounds; `wake.stir` is only for waking alone.
- Startup: preloading the 152 effect takes made the room's setup about 85 ms longer in a
  headless Windows measurement (137 ms against 53 ms, two runs); the loops load only when they
  first play. Phones will be slower; lazy loading per event is possible if needed.
- Found while making the previews, not changed here: the snack plays one bite, not three.
  [`snack.gd`](../scripts/activities/snack.gd) adds a bite on every frame after the first bite's
  midpoint, so `bites` reaches 3 inside the first BITE phase and CHEW goes straight to SAVOR. The
  sound follows each BITE phase, so a fix there gives three crunches with no audio change.

## Acceptance criteria

- [x] With sound muted, focus lost or paused, no room sound plays (`tests/room_sound.gd`).
- [x] Without the purchased files, every event is silent and the event map uses its own streams;
  the `audio`, `audio_variation`, `audio_mute` and `room_sound` suites pass either way.
- [x] Takes never repeat back to back; event-map takes keep the cue level and rate limits.
- [x] The character budget and the one-interface-sound-per-frame rule hold.
- [x] Music steps aside while the blob hums; room sounds never draw gameplay randomness.
- [x] Every licensed path in the game is listed in the manifest; the manifest records each
  archive's SHA-256 and licence; original archives are only read.
- [x] `fast` and `audio` tiers and `check_discovery.py` pass with the purchased files present.
- [ ] Owner listening review of choices and levels on Windows speakers and a phone
  (previews provided in the PR report).
- [ ] Owner decision on shipping the purchased sounds (release audio review).

## Open decisions for the owner

1. Approve or change the sound choices and levels after listening.
2. Ambience: fireplace room tone (proposed), light rain, or none.
3. Music: the six calm lo-fi/café loops with long gaps (proposed), fewer, or none by default.
4. Whether to ship the purchased sounds in the next release (release audio review and credits).
5. Character vocalisations the packs cannot supply (yawn, sigh, pant, snore): generate or commission
   an original blob voice set, or leave them silent.
