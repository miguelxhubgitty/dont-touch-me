# Don't Touch Me — Current state

Development baseline: Godot 4.7.2 stable on `main`. **Repository status checked November 28, 2026:** `main` at `bf877d0178f5` (last committed November 24). The four-animation milestone remains integrated through [PR #33](https://github.com/miguelxhubgitty/dont-touch-me/pull/33), with later mobile, audio and release-process work listed below. This file describes source control; deployed packages and App Store review status require separate verification. Use [the workflow](BRANCH_WORKFLOW.md) and [local checks](TESTING.md#development-test-runner) for new work.

## Implemented on main

- Mouse and native touch share the blob's hit rules. Accepted pokes roll +1.8–3.6 annoyance points before the gameplay streak multiplier. Blocked cardboard subtracts 1.8–3.6 and a background tap subtracts 0.9–1.8. Annoyance stays between 0 and 100. A streak expires 1.8 seconds after its first accepted poke or after 1.8 seconds without one. Four reaction pools avoid immediate repeats when selecting a new reaction. After three seconds, annoyance decays at 0.9 points per second for each second past the grace period, integrated over elapsed gameplay time.
- There are 17 regular reactions and one special wake reaction. Box cardboard and flaps block touches, peek eyes accept them, and BOX and RUN retain their protected timing. JUMP has ballistic flight, offscreen landing and return. [Movement continuity](plans/movement-continuity.md) protects SLIDE, JUMP, RECOIL, WAKE and the return glide until they settle, and new reactions start exactly where the body is. Idle breathing, gaze, blinking, sleep and wake remain active. Sleep starts after 18 seconds of inactivity once the blob is free to sleep.
- The [Stage 2 scheduler](plans/idle-stage-2.md) uses stage thresholds at 3, 9, 12 and 18 seconds. It waits for active idles to finish before applying the latest stage. Existing Stretch and Humming retain their voice cues. Yawn, Microsleep, Fighting Sleep and Sleep Twitch are silent.
- [Stage 3 animation polish](plans/animation-polish-stage-3.md) smooths the coverage of the closed eyes while the blob sleeps. An accepted poke during Yawn triggers the reaction immediately and plays a 0.18-second startled blink on the face. The mouth closes during the first 0.036 seconds.
- Recoil is a 0.9-second reaction in the lowest annoyance tier. Near an edge it travels less without reversing. Puffer-huff is a 1.35-second reaction in the second tier. The inflated body accepts pokes and the attached spikes are visual only. Both support the authored renderer and procedural fallback.
- The normal scene uses a textured body and authored Godot AnimationPlayer poses with a procedural fallback. The existing controller owns timing, movement, props, speech and input. Development uses Godot's basic font.
- [PR #18](https://github.com/miguelxhubgitty/dont-touch-me/pull/18) integrated kitten, puppy, robot and interaction cues. The [event map](audio/blob_events.json) defines cue timing and enabled states, and the [source register](audio/candidate_pack/SOURCE_REGISTRY.md) records provenance and notices. Background misses have a sound, and blocked cardboard remains silent. Sound defaults to off on a fresh profile, stops playback immediately, and remembers the player's choice.
- PRs #21–#27 added click attenuation, interruption fades, voice gain balancing, an editor-only audition scene, SHAKE voice timing, variation on eligible poke sounds, and saved volumes for User SFX, Character Voice, Character SFX, Environment and Music. The Environment and Music controls have buses available for future content. PR #29 shortened the click streak reset to 0.45 seconds. Gains remain normal for clicks 1–4, then decrease by 6 dB per click to −30 dB from click 9 onward.

## Recent integrations and review queue

- [PR #104](https://github.com/miguelxhubgitty/dont-touch-me/pull/104) merged the [ordinary Windows playtest](plans/pre-m4-player.md). It includes the unplaced bed and stool, earned Nightcap, and positioning with mouse, keyboard or touch.
- The [pre-M4 content candidate](plans/pre-m4-content.md) adds a Day Cap, Woven Mat, two earned items, familiar duet offers and refined room, animation and sound cues. The visual review and owner playtest precede the uncoached study. M4 is paused.
- The [contact and camera follow-up](plans/contact-camera.md) is ready for owner review on the pre-M4 candidate. After consent, holding and rubbing the blob pets it and releasing ends contact. The room eases closer during approach and back when giving space. Reduced motion keeps the base view. Sleep-entry polish remains deferred.
- [PR #103](https://github.com/miguelxhubgitty/dont-touch-me/pull/103) completes the [relationship milestone](plans/relationship.md) for the isolated combined source-run playtest. It adds slow approach, persistent comfort, consensual petting, voluntary welcomes, and a restored developer annoyance meter. The original reaction pools and temporary annoyance remain.

- The [cream-and-charcoal UI redesign](plans/ui-redesign.md) landed in [#102](https://github.com/miguelxhubgitty/dont-touch-me/pull/102). It establishes the six dock destinations, shared theme, illustrated cards, contextual cues and observation mode.

- The [M3 playtest](plans/m3-handbook-playtest.md) adds a skippable Blob Store encounter, an optional discovery guide, persistent Help and five sections in the existing Handbook.

- The [M2 companion playtest](plans/m2-companion-playtest.md) adds natural naps, blob- and player-initiated duets, and one saved musical preference. It includes timed and untimed replies for review in an isolated source profile.

- The T02 review branch adds a muted first visit with three persistent handbook entries and one earned Nightcap. The [discovery playtest](plans/t02-discovery.md) runs in an isolated Windows or Linux x86-64 source profile.

- [SaveStore profile locking](https://github.com/miguelxhubgitty/dont-touch-me/pull/95) is merged. Windows and Linux x86-64 source runs use an exclusive
  OS lock before reading or recovering a save. A second copy cannot write that profile. The
  [save-system plan](plans/save-system.md) records the desktop export and mobile/Web checks.

- The occupied-bed resize fix is in review. In the isolated spatial playtest, changing
  viewport size keeps a sleeping blob on the same bed when its landing still fits.
  See [the room playtest](plans/room-rearrangement.md).

- The isolated combined playtest has an Arrange mode for mouse and touch placement of multiple owned furniture pieces. SaveStore persists each position. See [the room playtest](plans/room-rearrangement.md).

- The isolated combined playtest now has one temporary bed using the existing furniture slot. Wandering and furniture approaches route around occupied floor space, and the bed selects the shortest reachable entry. Press N to view navigation. See [bed sleep activity](plans/bed-sleep-activity.md).

- The developer-only 2.5D prototype is in review. The isolated combined Windows launcher starts with perspective enabled and supports the same hop cycle during manual travel, occasional autonomous exploration, and approaches to the placed C4 stool. Furniture activity clips and player-facing movement controls remain future work. See [the playtest and design](plans/spatial-movement.md).
- [PR #84](https://github.com/miguelxhubgitty/dont-touch-me/pull/84) merged as `8c813de` after Windows and CI checks. Yawn uses the approved cavity and tongue shading in both renderers.

- [C4 furniture placement](https://github.com/miguelxhubgitty/dont-touch-me/pull/91) awaits visual
  approval. The bottom Furniture menu places the stock stool in a lower foreground slot and uses
  the existing inventory and SaveStore. The room also supports upper background placement. Both
  zones keep anchors outside the blob's travel band. Upper-center space is reserved for a future
  window. Furniture draw order is visual only. There is still no unlock source.

- C3 Wardrobe is in review on [PR #89](https://github.com/miguelxhubgitty/dont-touch-me/pull/89).
  The isolated Windows developer launcher grants the stock hat for review. Normal play still has
  no wardrobe unlock source.

Verified from GitHub on November 28, 2026; `main` last changed November 24. Check live PR status again before taking action.

- [#51–52](https://github.com/miguelxhubgitty/dont-touch-me/pull/52) integrated desktop/mobile orientation and the Settings layout, including saved orientation selections and volume controls. [#56](https://github.com/miguelxhubgitty/dont-touch-me/pull/56) integrated the iOS production preset, iOS Privacy Policy button and transparent launch screen.
- [#59](https://github.com/miguelxhubgitty/dont-touch-me/pull/59) and follow-ups addressed audio-test teardown; [#63](https://github.com/miguelxhubgitty/dont-touch-me/pull/63) tightened iOS/Android Privacy Policy touch handling; [#64](https://github.com/miguelxhubgitty/dont-touch-me/pull/64) added tiered CI checks.
- [#65](https://github.com/miguelxhubgitty/dont-touch-me/pull/65) and [#66](https://github.com/miguelxhubgitty/dont-touch-me/pull/66) protect movement continuity and contact sounds. [#69](https://github.com/miguelxhubgitty/dont-touch-me/pull/69) fixed Web rendering warnings, and [#73](https://github.com/miguelxhubgitty/dont-touch-me/pull/73) fixed the Web audio-bus order. Automated CI cannot prove audible Web output; verify in a real browser at the applicable release gate.
- [#70](https://github.com/miguelxhubgitty/dont-touch-me/pull/70) strengthened release package provenance, [#76](https://github.com/miguelxhubgitty/dont-touch-me/pull/76) forbids publishing debug APKs on GitHub Releases, [#75](https://github.com/miguelxhubgitty/dont-touch-me/pull/75) cleans up successful workflow fixtures, and [#74](https://github.com/miguelxhubgitty/dont-touch-me/pull/74) slimmed permanent agent instructions.
- Merged 2026-12-08 (`3e8d797`): [#81](https://github.com/miguelxhubgitty/dont-touch-me/pull/81) deterministic gameplay scenario runner with a run-wide test-profile guard, [#82](https://github.com/miguelxhubgitty/dont-touch-me/pull/82) local save system foundation (`SaveStore`; no feature registers a section yet, so the game still creates no save file), [#83](https://github.com/miguelxhubgitty/dont-touch-me/pull/83) customization C1 attachment prototype (placeholder hat, test-only). Nothing player-visible changed.
- Merged 2026-12-08 ([#86](https://github.com/miguelxhubgitty/dont-touch-me/pull/86), `01928a1`): scenario `restart` and `save_fixture` steps, which check saved data across real relaunches (each segment is its own Godot process in the isolated test profile). Web (IndexedDB) and mobile persistence remain manual release checks.
- In review ([#87](https://github.com/miguelxhubgitty/dont-touch-me/pull/87)): customization C2, item catalog, inventory and equipment rules, the `Customization` autoload and its `customization` save section, plus explicit export and pack checks for `assets/customization/*.json`. No wardrobe UI or unlocks, so nothing player-visible yet.
- Release preparation remains separate from development `main`: [#67](https://github.com/miguelxhubgitty/dont-touch-me/pull/67) documented the 0.1.1 plan; [#68](https://github.com/miguelxhubgitty/dont-touch-me/pull/68) is an open **do-not-merge** release branch; [#77](https://github.com/miguelxhubgitty/dont-touch-me/pull/77) is an open audio-polish checklist. Their presence does not establish a shipped release.

The global Codex instructions carry the multiples-of-nine preference for flexible design values. Existing specifications, measurements, IDs and engine versions take precedence; merged [#28](https://github.com/miguelxhubgitty/dont-touch-me/pull/28) established the repository copy.

Stretch, Humming, Recoil and Puffer-huff completed the animation milestone; their cues landed in [#38](https://github.com/miguelxhubgitty/dont-touch-me/pull/38). Recognizable-song ideas, emotional stages beyond inactivity, trust and auras remain deferred, not rejected. See [GAME_ROADMAP.md](GAME_ROADMAP.md).

## Evidence and release boundary

- iOS shows the in-app Privacy Policy button, reusing the Android implementation ([plan](plans/ios-privacy-policy.md)). Both platforms share the same script. Since the single-touch fix, it opens once per touch on Android and iOS: extra fingers are ignored until the first touch lifts or is canceled. A native iPhone tap, Safari handoff and VoiceOver still need checking.
- The production **iOS** export preset uses the registered App Store bundle ID `com.littlebutterflyproductions.donttouchme`, minimum iOS 15.0 and the preview's orientation feature. It sits beside the unchanged development **iOS Orientation Preview** preset (`.orientationpreview`, iOS 14.0). Both presets use the transparent launch image and show the Privacy Policy button. Release-branch finalization, signing, native testing, and App Store submission/review must be verified from the relevant release artifacts and App Store Connect rather than inferred from this development-main snapshot. See [release/IOS_EXPORT.md](release/IOS_EXPORT.md).
- [Android identity reconciliation](release/ANDROID_IDENTITY.md) targets the existing WANDIEL Play app. Version code 4 is provisional until Play Console's upload history is checked. The published-line privacy control needs a separate approved port before an update can ship.
- [Stage 4 audio export hygiene](plans/stage-4-audio-export-hygiene.md) is in review. It preserves the current enabled cues and adds an approved-stream manifest, a generated MIT notice and export/receipt checks.
- Test suites no longer report audio shutdown leaks. The warnings were stopped playbacks that Godot had not yet retired when a test quit; suites now drain them through `tests/audio_test_cleanup.gd`, and `tests/run.ps1` fails on any exit-time leak report ([plan](plans/audio-shutdown-cleanup.md)). Closing the game window while a sound is still playing can still print one leaked playback and its sound file at exit. That is Godot engine behavior ([godotengine/godot#76745](https://github.com/godotengine/godot/issues/76745)), not a gameplay leak, and the game is unchanged ([notes](plans/visible-audio-shutdown.md)).
- The iPhone launch screen shows the plain game background instead of Godot's logo. Every iOS preset must point both storyboard image slots at `release/ios/launch-transparent.png` ([plan](plans/ios-launch-screen.md)).
- The Sleep Twitch render test (`tests/animation_sleep_eye_render.gd`) failed on macOS because the window's focus event re-enabled the game's own clock during its first case (the game resumes processing on focus-in). The test now disables the actor's process mode so only its manual steps advance the blob. Assertions, gameplay and animation timing are unchanged ([journal](docs/INTERNAL_DEVELOPER_JOURNAL.md#sleep-twitch-test-and-window-focus)). Four other rendered tests use the same `set_process(false)` pattern and pass. Any change to them is separate.
- `audio_volume_controls` and `manual_landscape` failed intermittently in windowed CoreAudio runs for the same reason: window focus-in re-enabled the game's clock after the test had turned it off, so `idle_time` drifted. Their game instance now uses `tests/manual_blob.gd`, a test-only subclass whose real-time step does nothing, and each test sends a focus-in deliberately so the case is always exercised. HUD input, assertions and the game's focus pause/resume are unchanged ([journal](docs/INTERNAL_DEVELOPER_JOURNAL.md#hud-tests-and-window-focus)).
- Desktop and synthetic viewport tests cover the development tree. Physical Android/iOS touch timing, audio latency, focus/background behavior and device performance still need direct testing. Browser autoplay and mobile audio also need real-browser checks against a separately approved web build.
- The published **v0.1.0-alpha** uses its frozen, audio-free runtime. Its 24-second sleep threshold, procedural presentation and approved release typography belong to that historical source. Use the [release manifest](release/distribution/manifest-v0.1.0-alpha.json) for provenance and the [distribution registry](release/distribution/platforms.json) for recorded destination status. A merged development PR does not update a public package.
- The [journal](docs/INTERNAL_DEVELOPER_JOURNAL.md) preserves historical results and decision context. The permanent foundation branch is a separate read-only historical reference for this workflow.
