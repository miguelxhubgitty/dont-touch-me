# Rivalry experiment

**Current playtest** · [Build 8.5 · Nemesis learns a habit](#build-85--nemesis-learns-a-habit). Use `pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName Alpha020` with Godot 4.7.2. Add `-Orientation landscape` for wide play. Tap him, parry the weapon, then strike back. Use … for Settings, your record or surrender. For all eight sword leads in one practice match, run `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD -Fresh`.

## Approved revision — original performance

Replace the live silhouette in room.gd with the original blob_animationplayer.gd scene. Stage existing dependencies without companion autoloads. Each tick, advance the original pose clock, overlay defensive motion, and use the displayed outline for taps after prop checks. Keep the decoys artificial. Verify pokes, catches, restart, foreground protection and both layouts. Keep the five encounter rules and save format.

Owner approved R1–R5 separately from Alpha. scripts/blob.gd and the project.godot autoloads normally run companion gameplay. Stage a standalone project under ignored test-output with its own user directory. Preserve all companion code.

On press, resolve protection first, then exposed body. On drag, move props. After four pokes teach a dodge, then allow recovery catches, bait and taunts. Follow with a liftable pot, repairable barricade and two false targets. On success, play a distinct payoff, remember tactic and persist next scene. On return vary a familiar defence from recent wins or time away. Never require leaving. After the notebook repeat with variations.

Acceptance: mouse and single touch, both orientations, cues when muted, adjustable motion, forgiving repeated misses, interrupted puzzle restoration, no player save access. R5 covers playability. Enjoyment and voluntary return require owner playtesting.

## Experiment journal

Implemented on codex/rivalry. Run `pwsh -File rivalry/play.ps1` with optional -Landscape. The three dots pause and offer slower play and sound. Run one player window at a time. -Capture exercises two rounds with separate disposable test records. See [press, step, adapt and verify](../rivalry/room.gd).

R1–R2 use drawn poses and props with existing character cues. R3 retains up to 18 winning tactics. Repeat catches can provoke a feint, repeated lifts can lead to tied protection. Five minutes away enables a variation, four hours expands selection. Solved props stay solved. R4 added squash, tells and the notebook. R5 found a shadow transform that displaced the rendered hit area in landscape. Drawing ellipses in room coordinates fixed it.

Windows mouse completed all five on the guest profile. Rendered portrait and landscape checks passed along with fast (15 suites and 12 scenarios). No physical touch test or long absence study. Art and audio are provisional. Owner enjoyment review pending.

### Restored Alpha performance

The live blob now uses the original body texture, scene, AnimationPlayer, pose blending and hit outline. [Rival](../rivalry/rival.gd) adds defensive motion and calls the original walk shape while approaching the discarded pot. The room advances that actor manually and retains its own encounter audio, tap rules and save profile. Sleep stays disabled. Decoys use the same body texture with staged eye movements.

Use -Fresh for a disposable run through all five from the beginning. Omit it for persistent rivalry play. Both layouts passed rendered scripted cycles with authored and procedural poses, including moving hits, the protected barricade, save reload and the absence of Alpha autoloads. A first run leaked the unused spatial decorations. The adapter now frees them on exit. Physical touch and enjoyment remain owner checks.

## Continuous duel • approved expansion
Carry the same score and actor across ten defences and rematches. Count real touches, award one point per ten, count successful blocks once per response. After the original five, guard one side, power a field with two relays, time a parry, chase a sliding shutter, then combine relays and shield. On repeated successful tactics, change guard side or relay order. On skill use, throw a toy, shorten repeated distractions and offer duration or rebound upgrades. Never award a touch for casting. Persist counters and purchases in the lab profile. Check both renderers, scoring, counterplay and reload.

### Duel verification and playtest
Run pwsh -NoProfile -File rivalry/play.ps1 for a persistent match or add -Fresh for a disposable run. Use one window. In room.gd, contact counts touches and block counts deflections. Legacy scores infer nine contacts per completed five-stage lap. Earlier blocks were never recorded. Skills pauses play. Buy the toy, then either upgrade. Cast after the opening pokes, then tap the real target before the arc expires. A recent toy win halves its base window. Rebound grants a second opening after expiry. The score continues after the notebook.

Windows scripted portrait and landscape runs passed both actor paths, including two ten-defence laps per layout, score assertions, reload, skill spending, cooldown, learned resistance and rebound. Fast passed 15 suites and 12 scenarios. Render review moved the hint below the field and hid the heading behind Skills. Physical input, balance and owner enjoyment pending.

## Fight back • approved duel direction
The current notebook rolls over indefinitely. Replace it with a saved verdict. Ten clears win, seven blocks lose. On rematch reset the board, keep earned skills, remembered tactics, match record and best win streak. When unoccupied, bait a tap with a raised hand. Strike early and get swatted with a short toy jam, wait and punish the follow-through. Vary the tell with learned rushing. Preserve original poses and slow play. Verify results, interruption, rematch and save recovery.

### Match rules and verification
The HUD counts cleared defences against blocks. Individual touches still earn skill progress. The first ten encounters form one match. A saved result waits for Rematch. Older profiles keep their current encounter and start with no match blocks. Lifetime touch totals are retained.

In room.gd, step starts a raised-hand feint on Quick feet and later unshielded openings in encounters 6, 8, 9 and 10. A premature tap triggers swat and jams the toy for 2.7 seconds. Repeated rushing shortens the lead-in. Waiting out the sweep gives 1.08 seconds to counter. Slower play extends the tell and recovery. The actor adapter uses original side-eye, shake, squish and puffer poses with a temporary arm overlay. The verdict depends on finish and persists before the result screen.

Windows rendered scripted checks passed portrait and landscape, ten clears with six blocks on both renderer paths, seven-block defeat, loss reload, streak retention, jam and rematch. Reviewed result and warning captures. Owner tuning and physical input pending.

## Approved revision: provoke a continuous duel
Supersedes the ten-stage match above. Start every visit or aftermath in a quiet room without HUD. Cycle original relaxed poses and held props until a body hit. Interrupt, glare, pull back, lead with an attack. During combat rotate swat, slime and charge with visible tells. Resolve an incoming attack before body input. Block for an opening, score only actual hits, first to ten. Mix guards and movement without resetting the room. Show outcome, update streak once and retire HUD. Preserve lifetime contacts, purchases, results and learned tactics. Old board progress is retired. Verify idle immunity, real hit geometry, interrupts, both outcomes, restart and both renderers.

### Playtest journal
Run pwsh -NoProfile -File rivalry/play.ps1 with optional -Fresh or -Landscape. Start a fight by tapping the visible body. In room.gd, quiet cycles six pastimes. Rival uses original RoomActivities poses and props without the companion scheduler, furniture or receipts. Interrupt to glare and ease the character back to battle size. The first strike is unscored provocation. During attack tap the moving target, then the exposed blob. Missed attacks score for him. During guard he moves, protects his preferred side or uses a field, timed ring or sliding gap. A hit against a guard immediately gives him the next attack. Toy available during guard. A result lasts 3.6 seconds before settling back into the interrupted pastime from its beginning.

Lab profiles retain lifetime totals, skill purchases and match history. Each launch starts in peace with no unfinished score. Fixed puzzles, decoy and pot stages are preserved in 69efba3. No changes to Alpha. Windows rendered checks covered six interruption paths, slow mode, scoring, both verdicts, guard, toy, restore and idle return. Manual mouse check began during knitting, provoked the glare and a swat, and reached 1-1. The attack had already moved by the follow-up click, so tight block timing is verified by scripted checks only. Physical touch and balance pending.
Leaving the live duel alone from 1-1 produced a 1-10 loss and a return to knitting without HUD. Fast passed 15 suites and 12 scenarios.

## Approved sword exchange
Default lab run repeats the sword. -Mixed retains the previous attack rotation. Anticipate, swing rapidly, stretch the crossing window, then resolve one hit or one deflection. Compare a physical drag across the visible edge with the blade in room coordinates. Ignore resting taps, short or parallel motion, stale drags and inputs through menus. A late gold block stuns. On an ordinary block show his shield or dodge before the player's response. Preserve original relaxed routine and scoring. Test mirrored swipes, misses, perfect timing, follow-up input and both layouts.

### Sword playtest
One poke starts the duel. The first 0.18 seconds of the swing lead into a 0.90-second swipe window. The last 0.27 seconds glow gold. Slower play multiplies those durations by 1.6. A 32-unit drag crossing the edge at a sufficient angle deflects it. A 90 ms impact hold precedes recoil. A normal deflection allows a moving guard or dodge. A perfect one leaves a 1.17-second counter. Tap or sweep through the body. If you miss the blade, he scores. First to ten still wins.

Run pwsh -NoProfile -File rivalry/play.ps1 -Fresh. Add -Landscape for a wide room. Use -Mixed for the earlier swat, slime and charge rotation instead. The sword, trail and sparks are provisional Godot geometry. The original actor supplies poses. The test helper now propagates failure to the runner. Render review moved the tip clear of the skill buttons. Scripted mouse events exercised both blade directions, taps, parallel strokes, gold and normal timing, guard, dodge, counter swipe and missed strike in both layouts. Physical swipe comfort and balance need human testing.

## Stage B — approved sword playtest

Keep the experiment on codex/rivalry. A fresh player interrupts the reader, catches a projected sword with a finger or held mouse drag and replies with a new tap or swipe. Give the soft grip a visible wrap and brass guard. Retain the flat comparison, the earlier mixed attacks and the isolated profile.

At 8c870d0, room.gd blade() rotates a fixed length around a stationary offset. stroke() tests the chord of the entire drag, and clash starts from a preset angle. The actor leans separately in rival.gd. A capture at 933 ms showed a 3.8° change at contact.

    Sample a shared body and weapon pose from the current exchange clock.
    Project the steel and expose a line across its visible length in room coordinates.
    For one pointer, test consecutive samples against that pose during the crossing window.
    On first valid crossing, latch the pose, contact and timing. Consume until release.
    Hold for 90 ms. Recoil from that pose. Signal a defence or a perfect opening.
    Resolve the next fresh reply against the actual outline and visible cover.
    On a miss, carry the strike forward from its final angle and award one point.

Check both directions, both layouts and both actor paths. Exercise early, late, failed and repeated attempts, bent strokes, exclusion of the grip, menu and focus cancellation, resizing, duplicate events, no accidental reply and a clean isolated launch. Retain comparison timings and slower play. Physical reach, enjoyment and owner approval remain separate checks.

### Stage B playtest journal

Implemented in cb45bcb on the experimental branch. Draft #122 remains open for playtesting. The lab has its own settings and staging folder. No change to the Alpha project, release presets or save format.

Run `pwsh -NoProfile -File rivalry/play.ps1 -Fresh` for a portrait visit without saves. Add `-Landscape` for a wide window or `-Flat` to compare the same exchange without perspective. The earlier `-Mixed` rotation is still available. In combat, open the three dots to pause, change speed, reduce motion or mute.

On Windows, `pwsh -NoProfile -File rivalry/play.ps1 -Phone` makes a fresh Godot Web lab and serves just that output on a single private LAN address. It needs the Godot Web templates, Python and one active private IPv4 interface. Anyone who can reach that address can open the lab. Use a trusted network, open the printed address on the phone and stop with Ctrl+C. `-Web` builds the same files without starting a server.

Tap to interrupt. As the blade turns broad, drag across the steel in either direction and release. A shield covers a flank. Aim a new tap or stroke at the exposed body. A late block marked by a star gives a longer clear shot. The opening tap and the block never award a point.

- `sword.gd` samples body, grip and blade together, projects both faces and uses their visible span for interception. Edge-on captures exposed a forked tip. Joining the faces along their projected outline fixed it. The weapon withdraws behind the actor as `rival.gd` blends back to the original reactions.
- `room.gd` tracks one real pointer. Adjacent segments avoid awarding a block to a curve around the tip. A short pending contact lets a subdivided stroke finish its required travel without upgrading the original timing. A new gesture is required to answer.
- Windows rendered checks passed at 450 × 756 and 900 × 504 with both actor paths, including normal and perfect blocks, dodge, miss, follow-up, and existing duel outcomes and restore. Scripted 60 fps recordings show normal and perfect exchanges through 1–0. The live Windows mouse check reached a shield at 0–0 on slower timing. The follow-up click missed.
- Gesture checks passed at 30, 60 and 120 Hz, including cancellation, a held pointer, secondary and emulated events, and motion through the grip. Flat comparison checks passed. The project fast tier passed 15 suites and 12 scenarios.
- Loopback Chromium mouse and simulated touch each reached 1–0 in both orientations. Additional simulated touch runs at 390 × 844 and 844 × 390 with 2× pixel density retained the score after rotation. Actual phone networking, left and right thumb reach, human timing and subjective feel remain unverified.

### Stage B revision — front-facing swings and reading

The requested motion is the travel of the blade across the front of the rival. At 094ef58, sword.gd mirrors a single angled path from the nearer shoulder, so the crossing stays off to one side. The quiet reader and room.gd draw_book() both show the reader's printed spread to the player.

    Begin each duel with a horizontal cut. Commit one direction per wind-up.
    Alternate left and right travel, then down and up, then four corner-to-corner passes.
    Shift his weight and sweep the grip along the selected line while rotating the steel.
    Keep the projected edge in front through the playable window, including over his body.
    Freeze that pose on contact. Follow its direction on a miss and recoil away on a catch.
    Show only the outside covers, spine, page edges and bookmark through reading and closing.

Keep existing input, timings, scoring and original actor paths. Verify all eight traversals against the actual projected blade, including the first and last playable frames, catches, misses, rotation and control clearance in both layouts. Inspect the outside of the book during page turns, interruption and closing. Confine changes to the experiment.

#### Front swing playtest journal

Implemented in d8c3cf8 on codex/rivalry for draft #122. The same fresh launcher starts each match with eight repeatable swings. From the player's viewpoint the order is right, left, down, up, down-right, down-left, up-right and up-left. The direction advances once per attack even if the opponent changes sides or a block interrupts the motion. A new duel resets the order.

In sword.gd, _sweep moves the hand and turns the wrist along the selected path. The tip travels farther than the hilt. The steel passes in front of the body, briefly obscuring it. In rival.gd the Book subclass keeps the original gaze and page turns. The player sees the covers and spine. On interruption the prop continues from its held position as the book closes.

- A rendered browser swipe failed in both touch orientations. The finger and blade had passed between two samples and the old test measured distance using the later blade position. A 54 ms regression reproduced the miss. Checking the interpolated contact fixed it while retaining the original hold, timing, and guard rules.
- Windows rendered checks passed in both orientations. The two actor paths covered all eight sweeps across the silhouette, clearance from the HUD, misses and both block outcomes. The flat comparison also passed. Local Chromium reached 1–0 in portrait and landscape with both mouse and simulated touch after the fix. Physical thumb reach and on-device timing are still open.
- The fast tier passed 15 suites and 12 scenarios. Intermittent test-only WAV playback warnings stopped after the lab reused the existing test audio drain. Six consecutive verbose headless runs exited cleanly. Runtime audio is unchanged.

### Stage B correction — follow the tip

The horizontal pair should follow the owner's drawn low arc. In 574e97f, _sweep() starts with a near-upright blade and verify_sweeps() measures travel of the middle of its edge. The middle crosses him while the tip stays high overhead.

    Begin the rightward cut one body width to his left near eye height.
    Scoop out to the left, round the bend and skim across his front just above his feet.
    Finish beyond his right side. Reflect the whole stroke for the leftward cut.
    Lift and turn his hand through a shorter arc. Aim the projected tip at the curve.
    Keep the swipe on the visible steel. Catch and hold where it was intercepted.
    Carry a missed swing through the end of the arc before withdrawing it.

Check the opening, outside bend and low finish of the actual tip, blade clearance and a readable span through the turn. Verify catches, misses and both layouts, including slow play and the flat comparison. Keep the other six cuts, reader, duel timing and scoring unchanged.

#### Low arc comparison

Implemented in 38b7525 for draft #122. The rightward cut in sword.gd uses two joined curves. _low_cut finds the sword orientation that places its clipped tip on the curve while the wrist turns. The second cut mirrors it. The tip clears his lean on the follow-through. The red trace used for review is absent from play.

- The two projected cuts passed the room.gd tip checks, including the opening, bend, low pass, last playable frame and visible span. Both actor paths, both layouts, eight directions, normal and late catches, misses and 30/60/120 Hz input passed. Flat comparison passed. Windows renders covered portrait and landscape. Fast passed 15 suites and 12 scenarios.
- A late vertical drag missed as the blade rotated under it. A diagonal cross followed by a tap reached 1–0 in both orientations with Chromium mouse and simulated touch. These were scripted inputs. Physical phone timing and comfort remain unverified.
- Motion review is still open. The screen trace follows the request, but at the turn the blade becomes short, the grip rises away from the body and the guard crosses his eyes. Keep this as a comparison. A body-led swing with a fixed grip in a small 3D scene is a proposal only.

### Minimalist 3D comparison — first exchange

Approved as a separate, repeatable first exchange. The last trial in 38b7525 fits the sword to a screen curve. At the turn the projected contact span shrinks and the hand can move nearly a body height relative to the shoulder. Here the actor supplies the movement. Keep the player facing the rival at all times.

    Sculpt the charcoal body from the original silhouette. Let him read, breathe and blink.
    A poke interrupts him. Look up, close the book, brace and draw the practice sword.
    Turn his body and shoulder. Rotate the rigid weapon at the grip, low across his front.
    Slow the pass through reach. Project the actual steel into the current viewport.
    Test consecutive finger or held mouse segments against that moving edge.
    On contact, hold the pose, show impact there and recoil. Release before a new tap.
    A tap on the exposed body lands the counter. On a miss he completes the cut.
    Let the outcome read, then return to the book. No save or match progression.

Keep the original projected and flat trials accessible. Use one fixed perspective camera, warm floor and wall, soft shadows, simple steel and brass, two expressive white eyes and the outside of the book. No side view or player avatar. The 3D launcher is always isolated and fresh. Verify framing in both layouts, stable grip and blade length, a readable target at the turn, holds and misses, clean restart, cancelled and duplicate input, slower play, taps and swipes in the Windows and local browser labs. Record physical-device limitations separately.

#### 3D comparison journal

Implemented in [56111be](https://github.com/miguelxhubgitty/dont-touch-me/commit/56111be) on codex/rivalry, draft #122. This is one repeatable exchange for motion review. No save, match score or progression. The earlier duel stays available without the new flag.

- Run `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD`. Add `-Landscape` for the wide window. Use `-ThreeD -Phone` for a standalone browser playtest on one trusted private network and stop the foreground server with Ctrl+C. Use `-ThreeD -Check` or `-ThreeD -Capture` for the isolated regression.
- Tap the reader. When the sword comes forward, drag across the steel with a finger or the left mouse button. Let go, then tap the exposed rival. A missed strike, an expired opening or a successful counter each return him to his book. The three dots during the exchange offer slower timing, sound and resume.
- In three/model.gd, horizontal slices of the original body texture form an elliptical mesh. The same radii support the body tap. In three/exchange.gd, the grip travels around the shoulder and the rigid blade turns about that grip. The fixed camera projects the swipe segment onto the screen. The earlier sword.gd crossing test compares the pointer with that moving segment. The first wrist roll showed the thin edge. Turning the flat towards the player kept the blade readable. Bringing the spine of the book forward as he closes it cleared the body.
- The regression caught a repeated-input error. Clearing the last gesture's shared array could erase the current blade edge too. Assigning a new history array fixed it. The test checks taps, short and parallel drags, early, middle and late blocks, a held pointer, cancellation, a second pointer, focus, rotation, misses, counter and replay.
- Windows Godot renders passed at 450 × 756 and 900 × 504. The live swipe span measured 79–114 and 128–185 pixels respectively. A live Windows mouse trial reached the draw and miss. Successful blocks and counters were verified with scripted events and in the rendered local Web game using Chromium mouse and simulated touch in both orientations. Simulated high-density phone viewports also passed. Two additional Web runs rotated, missed and returned to reading. The earlier projected lab and the project fast tier (15 suites, 12 scenarios) passed.
- Physical phone networking, thumb comfort, mobile performance and subjective timing still need player verification. The temporary mesh, animation and cues remain experimental.

### Build 1 — 3D sword match

Approved for the experiment. The scene in `three/exchange.gd` returns to reading after one rightward swing. Retain it as a comparison. Use its rig, camera, body test, pointer handling and projected steel in the match. Use the eight directions from `sword.gd` and the score limit and late timing from `room.gd`. Keep the new session in memory.

    Wake the reader with a free tap. Start both scores at zero.
    Offer each cut on its own before it can appear in a pair or a triple.
    Decide the next sequence, occasional footwork and predicted cheek before their cues.
    Load the blade from the last pose and evaluate a fresh crossing at each swing.
    Miss -> one rival point. Perfect -> break the sequence. Ordinary -> reload or open.
    Hop only between swings. Settle the feet before a new wind-up.
    Tap the exposed rival with a new press. A visible guard protects only its own area.
    Record deliberate replies, forget spent predictions and offer easier singles after misses.
    Stop at ten for either player, perform the outcome and put the book back.

Acceptance includes matching motion and touch in both orientations, a readable final opening, no repeated score on held input, an exploitable cheek guard, physical continuity at a deflection, safe pause and rotation, slower timing, both endings and an immediate rematch. Keep the optional taunt trial separate. Further weapons and between-visit memory are outside this build.

#### Current playtest and experiment journal

[Build 1](https://github.com/miguelxhubgitty/dont-touch-me/commit/dee05c748e78160062fec23cc45fa5c23803010c) on [draft #122](https://github.com/miguelxhubgitty/dont-touch-me/pull/122) now runs with `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD`. Add `-Landscape` for a wide desktop window. Add `-Phone` for a foreground Web playtest on the same trusted private Wi-Fi. Open the printed address, rotate as desired and stop sharing with Ctrl+C. Use `-ThreeD -Single` for the previous one-swing comparison. The optional desktop `-ThreeD -Taunt` trial gives the player a chance to catch him showing off every third rival point.

Tap the reader. Swipe across the steel with one finger or drag the left mouse button, then release. A raised grip and “Again!” mean another cut is coming. A late block at the tip glint cuts the string short. Tap exposed body when the sword falls away. If he guards a side, poke the other one. First to ten wins, then he returns to his book. The three dots pause play and offer slower timing and sound. Each new fight starts fresh.

- [Swing poses](../rivalry/three/strokes.gd) keep the blade rigid through the eight arcs. An early rising diagonal left about 30 logical pixels to cross. Leading the change of pitch with the wrist opened up the blade. The smallest sampled active segment measured 56.8 logical pixels in portrait and 57.7 in landscape at the tested window sizes. [The scene](../rivalry/three/duel.gd) clears the previous stroke on reload so holding through two cuts cannot block twice.
- [Match decisions](../rivalry/three/tactics.gd) select a familiar string before it begins. The first pair follows two successful single blocks. A repeat can include a step. Completing two pairs allows a triple. After three of four replies on the same side he can show a buckler on that side. It has a cooldown and he forgets the evidence when he commits. A perfect block always leaves a clean opening.
- [Checks](../rivalry/three/check_duel.gd) passed with `-ThreeD -Check`, the separate taunt trial and Windows Godot captures at 450 × 756 and 900 × 504. They cover the tip and contact span across three stances, both pointer types, interruptions, scoring, both outcomes and rematches. The earlier single and projected checks passed. The fast tier passed 15 suites and 12 scenarios in a clean staging copy.
- Local Chromium playbacks reached 3–0 through the first pair with mouse and simulated touch in both orientations. Phone networking, real fingers, mobile performance and the feel of a full uncoached match still need human review. No Alpha profile or gameplay integration.

### Build 1 revision · Variety on every run

The previous tactics script spent turns on familiar strings and repeated horizontal recoveries. The owner requested visible variety even on a shutout.

    Shuffle one cut per family, then their opposites. Vary the rematch opener.
    Use one guaranteed direction per exchange before any interruptible follow-up.
    Choose additional familiar cuts, vary the step and plant before attacking.
    After misses extend the wind-up without spending a turn on a repeated direction.

Check both 10–0 extremes, rotation, early exits from strings and visible paths in both layouts. Retain score, gesture rules, guard and isolated sessions.

Implemented in [1f031cf](https://github.com/miguelxhubgitty/dont-touch-me/commit/1f031cf). Use the same Build 1 commands above and look for **Eight cuts**. This supersedes the old string schedule. The first four exchanges introduce the horizontal, vertical and both diagonal axes. The next four open in the opposite directions in shuffled order. Only the first fight always starts rightward. After two blocks, familiar follow-ups can appear every one or two exchanges. A step can come before a single or between cuts, with short returns to centre and longer hops across the room. A fading trace follows the actual tip. The guard still learns within one match.

Godot rendered checks passed at 450 × 756 and 900 × 504, including uninterrupted 10–0 and 0–10 runs logging eight distinct opening directions. Nine extra randomized two-layout runs passed, alternating the taunt option. The fast tier passed 15 suites and 12 scenarios. Real phone feel and uncoached timing remain open.

### One-cut camera comparison

Approved as an isolated experiment on the rightward cut. In the eight-cut game, Motion.swing drives the weapon around the actor. Its closest pass precedes the impact deadline. Test the camera separately from the path and from contact feedback.

    Select A, B or C and clear the prior attempt, including any active stroke.
    Start the same horizontal wind-up with the camera closer and near eye height.
    A uses the match pose. B and C step in and bring the edge to the camera centre at impact.
    Project the displayed blade and apply the existing crossing and fresh counter rules.
    On a miss finish the sweep. C alone adds a foreground slash or a stronger parry accent.
    Settle for a replay. Preserve sound and speed across switches.

Keep the regular match, scores, saves and progression outside the comparison. Verify keyboard and pointer selection, replay, pause, rotation, gesture cancellation, actual edge alignment, a common timing window, identical B/C geometry, physical clearance and rendered portrait and landscape views. No other attack changes until the owner chooses.

#### Comparison controls and evidence

[Implemented in fdfcb62](https://github.com/miguelxhubgitty/dont-touch-me/commit/fdfcb62b52c754b3d1c94e31af8c1ad760c80f34) for [draft #122](https://github.com/miguelxhubgitty/dont-touch-me/pull/122). Run `pwsh -NoProfile -File rivalry/play.ps1 -Compare`. Add `-Landscape` for a wide desktop window or `-Phone` to use the temporary private Wi-Fi launcher. Normal `-ThreeD` still runs the eight-cut duel.

Press A, B or C or tap its button. Each plays one rightward cut immediately. Space or a new tap on the waiting blob repeats it. The three dots offer slower play and sound. Let each cut land first, then cross the visible steel, release and tap him during recovery. Compare the sense of being attacked and how easily the player can find the blade.

- A uses the original stroke at the new camera height and distance. B advances the actor and grip together, moving the closest pass to the end of the same 0.90-second window. C renders the same stroke and adds a warm sweep across the foreground on a miss or a ring around a deflection. See [incoming, follow_through and foreground](../rivalry/three/compare.gd).
- [Rendered checks](../rivalry/three/check_compare.gd) passed on Windows at 450 × 756 and 900 × 504. The last sampled edge in portrait passed about 4 pixels from centre for B and C and 73 for A. The blade transforms matched between B and C across 55 samples. A first landscape pass obscured the hint, so all three share wider vertical framing in that layout.
- Scripted Chromium mouse and simulated touch trials covered selection, misses, a deflection and counter. A high-density simulated phone also rotated mid-swing and completed the next attempt. The previous duel and single-exchange checks passed alongside 15 fast suites and 12 scenarios. Physical phone control, subjective timing and the choice of treatment remain open.

### Build 1 · Impact on all eight cuts

The owner selected C in the one-cut trial and requested it throughout the moving match before Build 2. At 52199f4, [compare.gd](../rivalry/three/compare.gd) steps toward the player on the rightward cut and paints the deflection or miss at contact. [duel.gd](../rivalry/three/duel.gd) still uses a high, distant camera and rotates each stroke around the current lane.

    Keep C's low, fixed camera. Commit the existing lead, follow-ups, steps and guard.
    Wind up in the current stance. Swing toward the viewer along the chosen axis.
    Carry the body, grip and shadow forward together. Aim from either flank toward centre.
    Test the displayed steel against the same finger or held mouse stroke.
    On a catch, hold that pose, flare at contact and recoil to the original lane.
    On a miss, slash through the contact along the cut, follow through and recover.
    Finish or continue the string under the existing rules. Release before each new action.

Verify C's original rightward strike, both vertical and all four diagonal passes plus the return horizontal. Check that every cut reaches the player at the deadline with visible, swipeable steel, room to respond, no floor penetration and no jump after a catch. Check the effects against the blade, first-to-ten outcomes, adaptive guard, hops, pairs and triples, held input, pause, rotation and both layouts. Retain -Compare and -Single as controls. No new weapons, scoring changes, cross-session memory or Alpha integration.

#### Impact C playtest and journal

[Implemented in 785bf45](https://github.com/miguelxhubgitty/dont-touch-me/commit/785bf451ef3265e95e10a69bc5bc371108843058) on [draft #122](https://github.com/miguelxhubgitty/dont-touch-me/pull/122). Run `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD` and look for **Eight cuts - Impact C**. Add `-Landscape` or use `-ThreeD -Phone` on a trusted private network. The earlier comparison is still available through `-Compare`.

Tap the reader to provoke him. Drag across the blade and release. On “Again!” get ready to swipe a second or third time, even if he hops first. A late catch breaks the string. Tap the exposed side when he recovers. Each of the first eight exchanges opens with a different direction even when one player wins every point.

- [Motion.swing and finish](../rivalry/three/strokes.gd) bring his hand forward along each chosen arc. The approach converges from any lane. Vertical strokes need less forward travel because the outstretched grip is already closer to the viewer. The rightward stroke still reaches the same place at the same time as C. The blade now follows through past the viewer after the block deadline. On a catch he pulls back before swinging the blade aside.
- [Duel.pose and foreground](../rivalry/three/duel.gd) move the actor, shoulder and shadow together and place the parry ring at the swipe. A miss sweeps along the attack direction. The first vertical follow-through crossed the score in landscape, and the low draw put the guard below the floor. Adjusted the reach and height and attached the glint and trace to the centre of the clipped tip on the [mesh](../rivalry/three/model.gd).
- [Match checks](../rivalry/three/check_duel.gd) passed headless and in the Windows renderer at 450 × 756 and 900 × 504. Across eight directions and three stances the tip was closest on the final sample in each 55-sample pass. The projected swipe segment came within 7.1 logical pixels of centre on each pass and stayed at least 73 logical pixels long. Pairs, triples, footwork, both shutouts, guard, replay, slower play, cancellation, held input and both pointer types passed. The optional taunt, comparison and original single exchange checks also passed.
- The fast tier passed 15 suites and 12 scenarios. Scripted local Chromium mouse and simulated touch each reached 3–0 through the first moving pair in portrait and landscape. Physical phone timing and player comfort still need review. No changes to the match schedule, score, Alpha data or Build 2.

### Build 2 · Rematch

Approved for the experimental duel. At b6faf7b [duel.gd](../rivalry/three/duel.gd) resets every match to the book. [Tactics](../rivalry/three/tactics.gd) can call a cheek within that match. The earlier [room](../rivalry/room.gd) holds the practice record and distraction toy. Keep the fixed camera, Impact C strikes, steps, blade picking and combination rules. Make the rematch feel personal.

    Read the newest valid isolated record, or start empty for a disposable trial.
    Take forward earlier lab totals and bought toys once. Leave that lab intact.
    Read or sip tea. Hint at a single remembered guess. A free poke starts a new score.
    Commit one answer before his tell, with two ordinary turns between attempts.
        Same cheek on three of four replies -> cover that cheek on an ordinary opening.
        Three early catches in four -> check a familiar wind-up, then swing normally.
        Two pairs cut short on their first stroke -> try a different single without stepping.
    Spend the evidence when shown. Perfect parries still clear every defence.
    Offer the wind-up toy on regular openings. Unlock for one point or use it if owned.
    He follows it and drops his guard. Score only a separate, real body tap.
    Save earned hits, skills, outcomes, known cuts and one unspent guess, never a gesture.
    Count every tenth hit toward skill credit, even across defeats and restarts.
    At ten on either side save the result once. Retire an unused inherited hunch.
    Return to the other pastime. A relaunch also starts quietly with no partial score.

Check rematches, switching cheeks, familiar and unfamiliar cuts, perfect overrides, controlled delays, toy cooldown and upgrades, repeated input, both verdicts, interrupted and stale saves, fallback and disposable runs. Exercise normal and slow timings in both layouts with both pointer types. Keep the previous comparison scenes isolated. No additional weapons, Alpha changes or release work.

#### Rematch playtest and experiment journal

[Build 2 in 768db27](https://github.com/miguelxhubgitty/dont-touch-me/commit/768db27cc1d4ef82b359d6a36b7c71653eaf2f9f) is on [draft #122](https://github.com/miguelxhubgitty/dont-touch-me/pull/122). Run `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD`. Look for **Sword duel - Rematch**. Add `-Landscape` for a wide window or `-Fresh` for a disposable run. Use one persistent window at a time. The optional `-Phone` route keeps its own browser storage per origin. It depends on the browser retaining local data.

Tap him once to start. Cross the moving blade, release and either block the next cut or tap his exposed side. Try four replies on the same cheek, close the window and return. Watch his prop, block normally, then switch cheeks. The free first poke and a shield contact give no hit credit. A perfect parry still breaks a chain and leaves him open. At ten he returns to his book or tea.

- [Tactics.decide](../rivalry/three/tactics.gd) commits one guess before the tell. Three same-side replies in four can prompt a guard. Three early blocks in four can add 0.45 seconds to a familiar wind-up. Breaking two pairs with perfect first blocks can earn a planted single with a different lead. Each response spends its evidence. Two ordinary exchanges separate responses within a fight. The eight opening directions, Impact C paths and 0.90-second crossing window are unchanged.
- [Memory.restore](../rivalry/three/memory.gd) imports the earlier lab record once on desktop. The rematch saves two alternating generations under its own user directory, refuses a stale generation, and keeps totals and at most one unspent guess when interrupted. Restarting clears the unfinished score. A torn record falls back to its predecessor. This is an experimental single-window profile. It has no simultaneous-writer lock or Alpha integration.
- [Duel.cast](../rivalry/three/duel.gd) spends one earned point with explicit input or throws the owned toy. Pause also offers the unlock and shows the record. Each ten real hits earn one point across fights. The [wind-up duck](../rivalry/three/pastime.gd) draws his eyes and drops the shield during an ordinary opening. Tap him separately. It takes 8.1 seconds to recharge. Existing Longer lure and Rebound purchases still work. Further skill choices and weapons remain outside this build.
- The [match regression](../rivalry/three/check_duel.gd) caught a saved-number validation error during reload and a slow-play test inheriting the previous fight's hesitation. The reader accepts JSON numeric types and tests both isolated first attempts and deliberate rematches. Checks passed for both pointer types, both shutouts, steps, pairs, triples, perfect interruption, slower play, predictions, toy use, recovery, stale saves and replay. Windows Godot captures at 450 × 756 and 900 × 504 preserved the previous measured edge span and centre approach. The taunt, single-swing and A/B/C checks passed. Fast passed 15 suites and 12 scenarios.
- Local rendered Chromium trials with scripted mouse and simulated touch covered both orientations. A restart after four left replies produced a left guard, beaten by tapping right. A fixed-interval swipe fell for the delayed wind-up. Reading the cue instead allowed the run to continue. An ordinary mouse run earned a point across two visits, used the toy against the guard, scored and showed the purchase and eleven hits after another reload. Windows desktop launch and earlier record import were checked separately. The original record files retained their hashes. Human timing, real touch hardware and phone networking remain open.

## Build 3 · approved experiment

The 3D duel currently presents only steel contacts. Its record prices one toy and reads two legacy modifiers. Retain those outcomes, user directory and the entire camera-relative sword deck. Add a rising glove then lateral and straight punches, an optional double and a visible return to sword distance. Show lifetime progress apart from match score and let both losers and winners revisit illustrated feats and spend points.

    choose two early close exchanges independently of the sword deck
    project the active mitt, accept a fresh crossing during its attack
    deflect into another punch or a body opening, then withdraw
    settle once, persist points and earned illustrations with the result
    between exchanges offer eligible upgrades, or resume unchanged
    show a result, a replayable sketch and a rematch cue

Verify both orientations, held inputs, interruptions, variety even in a shutout, legacy records, unspent points, interrupted reveals, pause and alternate scenes. Newcomer enjoyment and phone ergonomics require human review.

### Build 3 journal · ea4fd54

Run `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD` with optional `-Landscape`. Use one persistent session. The old rematch directory holds the two saves. Use `-Fresh` for temporary practice. Poke, sweep horizontally across the rising red glove, release and tap the body. At exchange five a jab can continue into a hook. Perfect timing cancels the follow-up. Later exchanges rotate additional pairs. Only sword turns consume sword leads. See the ellipsis during play for scrapbook, tricks and comfort options.

The glove rig in boxing.gd projects its pad into the active camera. duel.gd routes inputs, scores and schedules. scraps.gd draws prototype sketches and handles purchases only between live actions or in pause. memory.gd accepts prior records, banks progress on losses and tracks unacknowledged point offers. Ten hits earn a point, the duck costs one, and both optional upgrades cost one each. Numbers above thirty remain banked. Optional challenges have no expiry.

Windows native rendered checks in both layouts covered both shutouts, all eight leads, perfect and regular blocks, the two-punch reply, result, scrapbook, tenth point, restart and both upgrades. Local Web mouse and simulated touch in each layout scored from the uppercut, crossed into sword range and visited the pause scrapbook. Single, taunt, comparison and project fast checks passed (15 suites and 12 scenarios). The comparison now opts out of reward intermissions. No physical phone, newcomer study, production export or release. The sketches, visiting props and sound cues remain provisional.

## Build 3.5 · approved combat and replay pass

In Build 3 duel.gd accepts the same shallow sweep against all three punches and offers the duck after an opening already exists. A repeated fixed sweep and centre tap won 10–4. scraps.gd collapses additional earns into a count. Keep the sword paths and timing, eight distinct leads, existing save and prices, ready comparison and original isolated exchange.

    tell rise / hook / jab with stance and directional marks
    meet the live glove sideways / vertically / with a short tap
    check sword contact across the projected edge in mixed play
    after repeated early sweeps, commit a false start before a real swing
    keep real timing readable and reward restraint with an exposed reply
    offer duck during boxing preparation, follow-ups or a guarded reply
    signal suspicion before use, let a rebound catch the second look
    resolve once, show each new sketch and perform a returning gag

Test cancellation, repeat inputs, first match and varied rematches, both orientations, reduced effects, saved achievements, interrupted combinations and avoiding double awards. Compare aimed play and the original fixed input against rendered frames. Keep later combat families outside this experiment.

### Build 3.5 journal · 05c8bbd

Run `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD`. Append `-Landscape` for wide play or `-Fresh` for a disposable practice session. Keep one persistent instance open. The application title changes while its save directory stays the same.

Follow the arrows on a rising glove (sideways) or hook (up or down). Tap and release the ring on a jab. Lift between moves. The sword uses the previous poses with an across-edge cue and a stricter crossing angle in mixed play. Repeated wind-up sweeps invite a false start and a predicted guard. Read the actual strike. Close-range counters now hold for 0.45 s and rebound off his cheek. Use a purchased duck in boxing preparation, a later combo wind-up or against his shield. A normal poke disarms suspicion. Rebound defeats the kick. The score slip stamps each new sketch. Tap stamps to inspect conditions. Later visits include sparring and a training band.

Two runs of the prior fixed mouse sweep and centre tap lost 2–10 each. Two screen-guided runs won 10–0 each, bought the duck and scored during a rematch distraction. These are automated inputs against the rendered local Web game, not human balance data. Native Godot checks and captures in both orientations passed, including gesture rejection, both shutouts, restart, feint, interruption, kick and rebound. Single, comparison, taunt and fast (15 suites, 12 scenarios) passed. The last headband alignment was rechecked in native captures. No physical touchscreen or uncoached player validation. Build 4 remains pending review.

## Build 3.5 · read the opponent

Owner requested physical fakes with a readable reset, four close tricks and a visible reaction when fooled. In duel.gd the sword barely loads, the HUD gives away the feint and boxing.gd shows the named punch during preparation. Retain the live strokes, timing, existing score, contact and skill rules. Show the real gesture at commitment. Use a short swish that cuts off as he pulls back. Keep the introductory prompts on genuine attacks.

    choose a trick once from prior play, spare a struggling player
    load a false direction or jab, dip, cover both cheeks or step away
    let an early swipe or a tap at the glove provoke a wink and cheeky tilt
    pull back into guard, load the real strike faster, preserve its full contact time
    show only the live target and require a fresh gesture
    on interruption re-cue the committed strike, never replay a trick or grant a point

Offer a temporary -ThreeD -Feints session to try them in order regardless of prior results. Verify the fake never scores, a held input cannot block the real attack, a perfect answer still beats the guard and a regular answer still allows a poke. Check quiet and slower play, reduced effects, interruptions, return visits, both orientations, mouse and touch events. Keep the default match and eight lead guarantee. Record the playable checkpoint before the separate first ranged experiment.

### Feint journal · 8c270a2

Run `pwsh -NoProfile -File rivalry/play.ps1 -Feints` for the disposable drill. Use `-ThreeD` for an ordinary returning duel. Append `-Landscape` for wide play. In practice odd exchanges use a sword decoy. Even exchanges show a jab into a hook, a dip into an opposite jab, cover into a jab and a retreat into an uppercut. In normal play he protects the first boxing lesson, learns from early attempts and varies later punches. He checks the weapon, winks if you take the bait and loads again over 0.54 s. The real contact interval stays 0.90 s. Released prompts name the committed move. A regular block after taking the bait can leave one cheek guarded. A perfect block still exposes both.

Both rendered Windows layouts passed. Native checks covered fresh gestures, a held stroke, guard, perfect answer, rotation and each dummy. The single, comparison and taunt controls passed. Scripted Web mouse and emulated touch each completed a 10–0 practice match. A second real-time pass deliberately bit on the opening sword and glove. The wide recording shows a recovery poke and the blob then guarding the repeated side. The hand switch was varied after the first run. Physical touch and human difficulty remain unmeasured.

## Build 4 · first return experiment

Continue the agreed sequence with a separately selectable disposable drill. The camera in exchange.gd already fixes a focal scale for either layout. duel.gd handles blade/boxing exchanges, an ordinary poke and scores. There is no ranged contact. Use the same room, blob, camera, button, pause and pointer behaviour. Keep the normal match unchanged.

    retreat behind two cushions and a board, peek, wind up, throw one toy
    project a high arc toward the player, grow and slow the toy at bat distance
    track a fresh sweep with a visible bat, clamp contact to the projected surface
    centre hit -> steer it back along the stroke, scatter the fort, expose the blob
    glancing contact -> deflect harmlessly, no point
    miss -> confetti and one point for him, no immediate extra throw
    allow one fresh tap on the exposed body, or recover after the opening expires
    return to an unhurried ready state and wait for another deliberate attempt

Prove that a held pointer, background stroke, stale gesture, menu input, rotation or pause cannot return a ball or score. Exercise both directions, both outcomes, a glance, timeout, slow timing and a repeat via mouse and touch in both orientations. Check that the ball, impact and bat agree in rendered play. No aiming puzzle, permanent awards or mixed-range scheduler in the first test.

### First barricade journal · cb572d5

Run `pwsh -NoProfile -File rivalry/play.ps1 -Barricade` with optional `-Landscape`. Tap the reader. Once the ring appears, sweep through the middle, lift, then tap the exposed blob. Clip the rim for a neutral deflection. After a miss he gets a point. Tap again for a new attempt. The score is local to the drill, which waits between throws. The ordinary duel and the feint drill remain separate.

The standalone exchange reuses the camera projection, pointer handling, profile-free controls, gaze and body ray. The barrel meets the stroke at contact. A return starts along the swipe, then bends toward the board. An initial tall arc intersected the score on wide displays. Scaling the height with available space keeps the whole streamer clear. A check now samples 46 positions on each arc. The fort, bat, ribbon and confetti use temporary geometry.

Windows captures passed in portrait and landscape. Headless mouse and touch-event checks passed at 450×756, 900×504, 390×844 and 844×390 for clean returns, rim clips, misses, repeated inputs, background motion, held input, pausing, loss of focus, resize and timeouts. Scripted real-time mouse in landscape and emulated touch in portrait both returned and scored, missed and then clipped the rim to finish 1–1. Project fast passed on staged files (15 suites, 12 scenarios). No physical phone, uncoached evaluation or production build. Keep this one-throw prototype independent while assessing how frequently it belongs in a duel.

## Build 5A–5F · The Living Duel

Approved experiment on the existing 3D branch. Choose the water balloon. Leave Alpha, the old comparison, the individual drills and the eight approved stroke paths intact. The quiet first poke starts one continuous first-to-ten match. The existing duel in duel.gd can alternate sword and close combat, but fort.gd has its own input, score and reset. Tactics learns timing and cheeks but uses a fixed close timetable. The three duck purchases and eight sketches in memory.gd and scraps.gd already survive a loss. Use those records, with compatible defaults and no new currency.

1. **5A.** Reuse the fort shot, projected barrel, silhouette and score. Replace the striped toy, ribbon, confetti and impact with a soft water balloon, wobble, a brief splash, an offended wet blink and droplets. A clean return breaks the cover. A fresh poke is still required. A rim clip is neutral. A miss gives him one. Keep a separate repeatable drill and an ordinary mixed game.
2. **5B.** Let completed exchanges influence the next distance and whether he tries an opposite gesture, delays or guards. Store at most one confident habit plus the existing visit history. Commit before the tell, allow mistakes and space out counters. Two misses spare a struggling player. Reserve enough scoring opportunities for all eight distinct sword leads and a close and a far turn even in a shutout. Extra opportunities in split games can support more punches, throws and combinations.
3. **5C.** Express confidence, suspicion, surprise, smugness, frustration, panic, embarrassment and determination with eye direction, weight and recovery. No explanatory personality labels. Preserve the original ink mesh, input geometry and strike timing. Finish each gesture before the next call for input.
4. **5D.** Improve the handover between props, silhouettes, contact feedback, projection, splash and shadow. Time short sound cues to committed actions, interrupt and mute cleanly, allow verified purchased effects in the private desktop lab only. Stage no licensed audio in Web output or Git. Keep native and browser fallback play.
5. **5E.** Give the duck, Longer lure and Rebound clearer tactical roles, make ten-hit rewards and new sketches legible, show how close the next unlock is after a loss and add a water callback. Preserve existing prices, unlocks, progress, replay and stacking. Slow and still options must not change outcomes.
6. **5F.** Test multiple fresh and returning fights with cautious, fixed, hasty and aimed input. Inspect the rendered character, score, live targets, interruptions, settings, rewards and restarts. Rebalance and retest. Keep evidence of automation distinct from a human playthrough.

    on a poke, read the existing two-slot record and start at 0–0
    after each settled exchange, select an eligible range from prior outcomes
        budget unrevealed sword leads, first gloves and first water balloon
        decide one prediction or an honest attack before the player acts
    enter from the previous pose and offer a full, clearly marked response
        glove / blade -> deflect, possibly continue, or leave a reply
        balloon -> bat through the centre, clip the edge, or get wet
        spend a legal distraction only once, preserve his suspicious kick
    accept a new poke on the visible, uncovered body during a reply
    settle one outcome, learn, save the score, skill balance and sketches together
    celebrate safely, then continue or show a result and offer a rematch

Verify held and cancelled pointers, late releases, focus changes, rotation, HUD-only taps, pause, transient effects, clean misses, glances, old slots, stale writes, interrupted purchases, all eight paths and the terminal point. No automatic publication, production export or profile migration. The required gate is usable play with ordinary inputs.

### Design references

Use [anticipation, staging and follow-through](https://evl.uic.edu/datsoupi/251/docs/12AnimationPrinciples.pdf) for the weight of the balloon and the delayed wet blink. [Game AI Pro on believability](https://www.gameaipro.com/GameAIPro3/GameAIPro3_Chapter01_The_Illusion_of_Intelligence.pdf) informs the visible, fallible predictions. [Alex Jaffe on contact pauses](https://media.gdcvault.com/gdc2024/Slides/GDC%2Bslide%2Bpresentations/Jaffe_Alex_Player_Mythologies.pdf#page=29) motivates keeping impact emphasis short. [Ryan, Rigby and Przybylski](https://selfdeterminationtheory.org/SDT/documents/2006_RyanRigbyPrzybylski_MandE.pdf) informed the emphasis on player choice and mastery. These are design hypotheses for this experiment.

### Build 5 playtest journal

Completed on the experimental branch for review, December 27, 2026. The public Alpha and its saves stay separate. The controls below run from a checkout at the root of this project on Windows with PowerShell 7 and Godot 4.7.2 on PATH.

```powershell
pwsh -NoProfile -File rivalry/play.ps1 -ThreeD
```

- Tap the reading or resting blob to provoke a first-to-ten duel. Swipe across the blade. Follow the gloves' marks, tapping a jab and cutting across a hook or uppercut. A false start can lead to another wind-up. Respond when the attack commits.
- When he hides, wait for the white ring, then swipe **through the balloon**. The bat follows the stroke. A clean return soaks him and opens a short chance to tap. The return itself earns no point. A rim clip is neutral. A miss splashes your side and gives him one. Tap the exposed side when a shield covers a cheek.
- Every ten landed counters gives a skill point. Spend one on the Wind-up Duck, then choose Longer lure or Rebound. Interrupt a punch, a combo follow-up or a guard, then tap while he is distracted. A suspicious rival can kick the toy back. A normal hit clears that suspicion. The pause menu has Tricks and the nine-slot scrapbook, plus sound, speed and effects controls.
- Append `-Landscape` for wide play. `-Fresh` discards the session on close. For a return visit use just one persistent duel at a time and omit `-Fresh`. A new fight always starts 0–0. The two-slot lab record retains earned progress and one prediction. The earlier projected duel record can supply the initial profile. No Alpha autoloads are used.
- Replace `-ThreeD` with `-Barricade` or `-Feints` for disposable practice. `-ThreeD -Web` prepares a local, public-sound-only browser test. `-ThreeD -Phone` serves just that test on one active private LAN address while the command is running. Only use it on trusted Wi-Fi. Never serve the repo or the test-output directory.

#### What changed

| Step | Source | Effect |
| --- | --- | --- |
| A · 602f293 | [Return shot](../rivalry/three/return_shot.gd), [practice](../rivalry/three/fort.gd) | One projection, swipe test and wet response in live play and practice. The bat and ball share the visible contact. Held touches cannot double as counter pokes. |
| B · d6bf46e | [Tactics](../rivalry/three/tactics.gd), [memory](../rivalry/three/memory.gd) | Choose distance after a settled turn, reserve the eight unique sword leads, a glove exchange and a throw. Read prior timing, cheek and stroke habits. Commit the response before its tell. |
| C · 0a05f67 | [Attitude](../rivalry/three/attitude.gd), [model](../rivalry/three/model.gd) | The blob glances, braces, winks, gloats, shivers or does a double take over the existing poses. A checked sword and boxing decoys remain playable. |
| D · b3edbb2 | [Props](../rivalry/three/fort_props.gd), [sound](../rivalry/three/duel_sound.gd) | Mirrored grip, soft shadow, arcing water and wet blink. The committed throw, hit, splash and drip have different cues. Pause, focus loss and mute stop both voices. |
| E · a946367 | [Scrapbook](../rivalry/three/scraps.gd) | The first returned balloon **and** poke earn All washed up. Watch for the umbrella on a quiet visit. Locked sketches give a clue. A winding key, rolling toy and timed demonstrations explain the rewards. |
| F · 86bfb3e | [Duel](../rivalry/three/duel.gd), [gloves](../rivalry/three/boxing.gd) | Repeated play exposed an obscured first sketch, shrinking gloves and an unclear goal. Notices now avoid the impact, the mitts tuck away and the opening names the objective. The approved blade paths and timing are unchanged. |

#### Local sound selection

The lab works without private files. With the licensed Cozy SFX Complete WAV archive already available to its owner, `python rivalry/stage_sfx.py "<archive>"` prepares an optional cache under ignored `test-output/rivalry-sfx`. Python 3.11 or later is needed for that step. [The allowlist](../rivalry/stage_sfx.py) reads just the chosen members after verifying the [existing archive identity](../tools/audio/licensed_audio.json). It produces 43 short effects for 21 actions. The desktop launcher's process passes the location to Godot, which checks each take before loading it. Missing takes fall back to existing project effects. See [licensing](../audio/LICENSED_AUDIO.md). Keep the cache and audition material private. No music, production export or Web packaging of purchased audio.

#### Evidence and limits

- [Combined regression](../rivalry/three/check_duel.gd) and [throw regression](../rivalry/three/check_fort.gd) passed via `-ThreeD -Check` and `-Barricade -Check`. In 54 complete schedules, 714 exchanges produced 31 range sequences. All included the eight leads, close combat and a throw. Also checked guard predictions, gestures, pauses, interrupted returns, slow play, purchases, old slots, stale writes, the ninth sketch, restarts and score resolution. The disposable throw checked four viewport sizes.
- Original `-Check`, `-ThreeD -Single -Check`, `-Compare -Check` and `-ThreeD -Taunt -Check` passed. Project fast passed 15 suites and 12 scenarios. Audio passed 11 suites. Tested the public fallback separately. No paid takes were in the Web staging project or the Web pack. All 43 local hashes matched.
- Desktop Windows OpenGL captures at 450 × 756 and 900 × 504. A scripted match earned the duck and an umbrella in landscape. A separate portrait launch restored ten hits, one victory, the duck and the same sketch bits, then used the distraction to score. A fresh portrait fight also covered a miss on the player's side. An eight-second sampled muted interval contained no audible samples. The desktop recordings are private. They use scripted input and the game mix.
- Desktop Chrome with scripted mouse and emulated touch, reading only the rendered picture. Repeated swipes lost 6–10 and 3–10. A later, deliberate strategy won 10–5. Repeated right-cheek taps met two correct guards. Focused runs in both orientations won, returned the balloon, bought the duck, reloaded, inspected settings and used the duck. These examples do not estimate human difficulty. Direct Windows mouse inspection covered opening, pause, slower play and a locked hint. The desktop tool's latency precluded manual reaction timing.
- Review question. The return and embarrassed blink give the player a distinct payoff. The opponent can deny a predictable poke, yet a very accurate defender can keep him scoreless. Assess the challenge and desire for a rematch before changing scoring. Physical fingers, acoustic listening, human enjoyment, other platforms and production packaging are unverified. No merge or release.

## Build 5.5 · Read the return

The owner approved a more challenging opponent in the combined experiment before another weapon. In [Build 5's chooser](../rivalry/three/tactics.gd) a cheek gets three votes out of four and a centre poke falls on either side of a single pixel. Every neutral shield catch then goes back through the regular schedule. In [the duel](../rivalry/three/duel.gd), all hits of a combination share one range. A perfectly timed parry ends the sequence, while an accurate but repetitive defender can answer the same way all match. Both new Windows browser baselines at 1138544 won 10–0 using the picture to block and a fixed relative poke.

Keep his points earned through real contact. Let him read the return poke, make a visible bet and press after a correct catch. Use the existing sword, buckler, feint, boxing and balloon performances. Give a successful defender a change of rhythm and sometimes a change of range within the same combination.

    after a settled reply, remember the body-relative lane of the poke
    before the next attack, consider repetition or a clear alternation
        commit a visible guard before the player acts, allow an exposed cheek
        if a player breaks pairs on a fixed beat, vary a familiar preparation
    on a tap into the visible shield, deny the poke without scoring
        use that extra turn for a counterpunch when the range budget allows
        telegraph the actual blow, keep a perfect block and the duck useful
    after sustained success, occasionally finish a sword pair with the gloves
        choose the follow-up from prior strokes, reserve a clean attack between tricks
        reward a perfect opening parry by cancelling the whole sequence
    settle just once, ease off after misses and reclaim the eight leads

Preserve all eight camera-relative sword paths, the full 0.90-second live interval, the first honest boxing lesson, at least one throw and close exchange even in a shutout, the separate drills, scores, skill prices and existing saves. No reading a live finger, invisible cover, automatic point for a prediction, or pressure spiral on a struggling player. Preserve delayed and reduced effects, focus, resize, pause, fresh gestures and deliberate changes of tactic. Check the defensive answer on the actual projected body. Measure guards, committed follow-ups and points for predictable, responsive, hesitant and expert play. Compare both orientations on screen and separate scripted evidence from manual evaluation. Keep Alpha, releases and M4 out of scope.

### Build 5.5 playtest journal

Implemented in [a217663](https://github.com/miguelxhubgitty/dont-touch-me/commit/a217663046c29362b55ae95deb310db2a18e5b8c). Run `pwsh -NoProfile -File rivalry/play.ps1 -ThreeD -Fresh` for a disposable session. Add `-Landscape` to start wide. Omit `-Fresh` for the existing duel record and keep a single persistent instance open.

**Try it.** Poke him to start. Tap a jab, swipe sideways through an uppercut or vertically through a hook. Cross the moving blade and release between strokes. Bat the water balloon through its ring, then tap the exposed blob. Try tapping the middle on each opening. When he guards, switch cheeks for a point or deliberately hit the shield. The shield itself is worth nothing. Watch for a counter with the glove on that side. A late gold parry still ends the combination before he can put on the gloves.

**How he decides.** [Tactics](../rivalry/three/tactics.gd) looks at four completed attempts relative to the moving body. He can bet on three consistent cheek taps, a strict left-right pattern or repeated centre taps. He can be wrong. The centre read lasts only for the match. The existing save can still carry one prediction into a new visit. The visible disc covers the predicted side as he leans. Tapping his other cheek still works.

[The duel](../rivalry/three/duel.gd) commits the follow-up before the sword lifts. After two landed pokes he can close in after the parry. A horizontal habit suggests a hook, a vertical habit suggests an uppercut and an unclear stroke suggests a jab. Repeated early blocks can draw a false start. A shield catch after a sword can buy him a one-two when the score leaves enough room for the remaining leads. He changes the order on a later catch. A struggling player gets longer, simpler openings after two lost exchanges or a three-point deficit. Blocking only the first part of a pair no longer clears that relief. Each live strike still gives 0.90 s on normal speed.

**Refinement.** Direct mouse play showed the instruction could lead the target. Action prompts now appear with the live guides. A new failing rotation check caught a sword reappearing in a counter. [The gloves](../rivalry/three/boxing.gd) now pull back from the current pose with the same hand and the sword stays put away. [Regression checks](../rivalry/three/check_duel.gd) cover both parry timings, visible guard geometry at all three positions, delayed input, interruption, score and relief.

**Measured comparisons.** Each row used the same 18 seeds per revision. The isolated Godot driver knew the simulation state and sent timed gestures. The numbers describe those strategies only.

| Strategy and measurement | Build 5 · 1138544 | Build 5.5 · a217663 |
| --- | ---: | ---: |
| Always tap centre · pokes stopped by the shield | 12 | 36 |
| Strictly alternate cheeks · pokes stopped | 0 | 36 |
| Block on a fixed rhythm and fail to wait for a delayed wind-up · points the blob scored | 0 | 33 |
| Read the guard and switch to the opening · pokes stopped | 0 | 0 |
| Always parry perfectly · player shutouts | 18 | 18 |
| Deliberately miss most attacks and all follow-ups · player hits | 31 | 59 |

Even the fixed-rhythm player still won all 18 matches. A precise defender can still shut him out. How much pressure feels fun on a real phone remains an open question.

**Windows verification.** Godot 4.7.2. The combined checks, taunt, barricade, original 3D, comparison and earlier flat checks passed. The committed schedule test covered 60 matches in 792 exchanges. A separate local stress run covered 18,000 schedules, 281,692 decisions and 6,022 distinct range sequences. Every match included all eight sword leads, gloves and a throw. The project fast tier passed 15 suites and 12 scenarios on an isolated copy.

- Direct mouse play on an intermediate revision at 0.09× simulation speed accommodated desktop control latency. The shield caught a poke at 4–0. Blocking his jab and hook, alternating cheeks and then breaking that pattern earned the Wrong side sketch on the way to 10–0. This verifies control flow only.
- At normal speed, scripted Chrome mouse and emulated touch read the rendered frames. Both directions of a mid-jab orientation switch preserved the score and lead glove. Both runs finished 10–0, reloaded their progress and used the duck. A previous portrait attempt finished 10–1.
- Separate Godot recordings used scripted input at 60 fps. The same four centre taps led to a catch and a deliberately missed hook in landscape (10–1), or a successful change of cheek in portrait (10–0). The recordings stay local. A separate rendered upgrade from 1138544 in landscape to a217663 in portrait recovered ten hits, a win, sketches and the duck, then recorded one normal poke and one distracted poke.
- The first accelerated upgrade harness expected the duck on turn one. The rematch opened with a sword, so the returning record correctly ended at twelve hits. An accelerated exit on the old revision also reported the reward WAV still active. The rendered upgrade was clean. Two headless repeats passed with the test helper watching the playbacks and enough time for the dummy mixer to retire them. Gameplay audio is unchanged.
- Physical touch, human difficulty, non-Windows platforms and long-term replay appeal remain unverified. No new weapon, Alpha changes, merge or release.

## Build 5.6 · Your side of the duel

**Approved and implemented in the isolated playtest.** The owner likes the bat swing and wants the parked bat removed. They want to see their own parries and successful hits, be able to leave or concede, and keep a lasting score against the blob.

### Starting point in Build 5.5

The bat appeared late in the wind-up and stayed visible throughout flight, even before input. The drill expected that pose. [Duel.deflect and resolve](../rivalry/three/duel.gd) already knew where a parry and a successful poke landed. [Memory.record](../rivalry/three/memory.gd) tracked match victories and losses separately from lifetime hits. Only the pause menu showed the totals. There was no surrender action.

### A player weapon appears only in motion

- Leave the room quiet and the first provocative poke bare. Hide the bat until the player actually sweeps. Keep the ring, sweet spot and existing follow-through. A miss sweeps out of view. A stationary press, stalled drag or release never parks the bat.
- On a successful sword parry, bring a slim player blade in from the near edge along the last swipe. Make it meet his blade at the actual contact point on the contact frame. Reuse the current recoil, spark and sound. Give a perfect block a gold glint and a stronger knock-away within the same recovery. A feint or missed swipe gets no clash.
- For a scoring tap, show a quick, playful bop at the tapped spot. Use the rounded pommel after steel, a glove after boxing and a short bat swing after a balloon return. Use the original poke for a duck distraction. The existing squash starts immediately. Nothing stays on screen to hide the next cue. Reduced effects use a brief contact mark instead of a foreground sweep.
- These are visual responses to accepted inputs. They introduce no additional aim check, damage, scoring, hit pause, weapon selection or extra gesture.

### Matches and the lasting rivalry

- Keep the current first-to-ten HUD. Show a separate **Matches won** line such as **You 7 · Blob 5** in pause and results, with a brief tally at the start of a rematch. Advance the winner's number once and let the blob react. The quiet opening stays clear.
- **Surrender** during active play asks “Give him this match?” with “Keep playing” and “Surrender”. Confirming ends the match at its actual score, gives the blob one match win, resets the player's win streak and lets him grin and wear the crown. Show “You surrendered” with Rematch and Let him rest. Keep earned progress. Never fabricate hits or a ten-point score.
- **Quit** separately confirms leaving an unfinished match. Keep earned hits, skills, sketches and completed results. Discard the current exchange and award neither side a win. Close the desktop playtest, or return to the quiet room on Web. Losing focus, rotating, dismissing a prompt or a crash cannot surrender a match.
- Use the existing local duel record with its save conflict checks. Previous victories and losses count immediately. Practice stays temporary and clearly labelled. No new counters, cloud save, Alpha changes or migration.

### Decision flow

    while defending
        show the bat only for a moving swing or its existing follow-through
        on a confirmed steel parry, flash the player blade at the accepted anchor
    on a scoring poke
        draw the contextual bop at the recorded tap, use the existing score path
    when paused
        freeze input and the exchange while confirming the choice
        cancel -> clear held input and return to the same exchange
        quit -> retain earned progress and leave without recording a winner
        surrender -> finish once with blob as winner and reason surrendered
    when a match ends
        latch the result before accepting another press
        record the actual deciding hit or a concession without a new hit
        checkpoint once and animate the match totals from the existing record
        if saving fails, show the existing warning and retry without another result

### Acceptance

Test mouse and simulated touch in both orientations. Inspect all eight sword angles, ordinary and perfect contact, fake-outs, misses, a stalled bat, glances, boxing, balloon returns, the duck and reduced effects. The next cue must remain visible. Preserve timing, hit detection and input isolation. Replace the parked-bat assertion with hidden-at-rest, moving-swing and accurate-contact checks. Verify both exits at 0–0 and 9–9, cancellation during a combo, repeated confirmation, rotation, interrupted saving, pending unlocks, restart with an existing record and practice isolation. A normal win, normal loss and concession each advance exactly one total. Quit advances neither.

### Build 5.6 playtest journal

Approved proposal 7bc1348. Implementation 65a4d55 and readability pass 3bbf49a. Experimental only.

- [Player.draw](../rivalry/three/player_weapon.gd) follows the accepted swipe across the projected contact. The blade, glove and rounded pommel are short first-person overlays. [ReturnShot.projectile](../rivalry/three/return_shot.gd) reuses the 3D bat for the return and the scoring tap. The player cannot earn another hit from the animation. The quiet opening and duck keep the bare poke.
- [Pause and results](../rivalry/three/scraps.gd) show the existing local match totals. [Duel.leave_match](../rivalry/three/duel.gd) records a concession once, keeps the actual round score and uses the normal end sequence. Quit keeps previously checkpointed progress. Desktop closes and Web returns to the room. Practice is temporary.
- Direct Windows mouse play at reduced game speed covered an uppercut, sword parry, both counter taps, surrender while leading 2–0, the 0–1 match total, rematch and native Quit. Full-speed screen-guided Web runs reached 10–0 using landscape mouse and portrait simulated touch. The landscape test initially kept looking for the old results screen after winning. The new tally added coloured pixels to its search region. The screenshot confirmed the win. A separate browser run rotated during confirmation, quit a rematch and retained the single concession after reload in each orientation.
- [Match checks](../rivalry/three/check_duel.gd) passed both orientations including cancelling during a combination, duplicate confirmation, 0–0 and 9–9 exits, reopening saved records, a simulated save failure and retry, and an unclaimed tenth-hit reward. [Return drill](../rivalry/three/check_fort.gd) passed four sizes with mouse and simulated touch. Fast passed 15 suites and 12 scenarios. The final presentation adjustment also passed the headless match and a rendered eight-direction check in portrait and landscape, including perfect parries, reduced effects and a clear reply.
- The most convincing moment was giving him a match while ahead and seeing his grin and crown. The brief clash makes a block easier to read. The solid backing keeps a steep parry clear of the score and cue. Timing and scoring are unchanged. Physical touch, other operating systems and human difficulty remain unverified. No Alpha or release changes.

## Build 6 · The Rivalry

**Approved 6A–6F.** Work on the experimental match in draft #122. Finish the whole batch before testing. No merge, release or replacement of the installed game.

### Baseline and decisions

- [The duel](../rivalry/three/duel.gd) already judges eight sword leads, gloves and water. Keep first to ten, the camera, real targets and the return. Add short impact holds after judgement, directional recoil, a deciding point at nine each and a chance to draw his guard with a swipe.
- Extend [his reactions](../rivalry/three/attitude.gd) with post-surrender pride, rematch demands, confidence, training and learned responses to ducks and repeated parries. He can make the wrong choice. Give struggling players breathing room.
- [Memory](../rivalry/three/memory.gd) already computes points from hits less owned tricks. Keep all existing purchases. Expand to three paths of four tricks, each costing one point per ten scoring pokes. Limit interventions by timing, charges or cooldowns. A second chance never pays twice for one exchange.
- Extend [the scrapbook](../rivalry/three/scraps.gd) with six persistent dares, earned looks and an offline rotating daily. No streak penalty for skipping a day, account, new currency or compulsory overlay. Keep the bare room opening.
- The existing buckler guards one cheek. Have him peek, commit to the side of a decoy, then bash if the player waits or gets caught. Deflect the oncoming shield with a fresh swipe, topple him, then poke. Attach it to an earned opening so no sword lead disappears. Perfect interrupts still win.
- Refine the room, weapon, shadow, match UI and illustrated record. Add opt-in phone haptics and provide a private, self-contained candidate audio path using the existing licensed cache, with public fallback. Keep the default Alpha entry, release tools, Alpha data and older drills isolated.

### Pseudocode

    on new match
        restore rivalry data with missing optional fields defaulted
        reset charges and round counters, select the offline daily by local day
        choose his performance and next range using prior evidence
    on accepted input
        judge against the visible target, apply at most one tactical response
        animate brief contact, never spend a live input window on impact hold
        when a committed shield catches or times out, telegraph a bash
        a fresh crossing throws the shield aside and opens a counter
    on resolution
        keep one point at most, record learned habits, challenge progress and prizes
        checkpoint with existing generation protection before showing awards
        interrupt only on an earned point, allow later, buying or returning to play
        distinguish completed matches, concessions and abandoned rounds

### Acceptance

After F, exercise eight leads, perfect and missed contacts, cue legibility, shield turns and interruptions, duck adaptation, skill costs and charge limits, day changes, duplicate prevention, old and stale saves, both exits, mobile controls and calm feedback. Inspect both orientations. Run the lab, fast regressions and rendered inputs. Validate private staging and the public fallback separately. A human choosing to rematch, physical phone feel and signed update behavior require their own evidence.

### Build 6 playtest journal

Approved design a7f0510. Implementation 4e10c77 on the experimental branch in draft #122. The Alpha game, store presets and release tools remain separate.

- **Play.** Poke him to start. After a parry, tap his exposed cheek. To pull the guard aside, swipe from outside toward one side and tap the other. When he raises the bash shield you can also wait for the charge and swipe horizontally across the advancing disc. Poke during the stumble. A held swipe from the wind-up cannot pay for the block. The deciding point gets its own short beat at 9–9.
- **Return.** Wins, losses, surrender, predictable blocks and repeated duck distractions change his next performance. Perfect defence still interrupts him. All eight sword leads, gloves, barricade and balloon remain in the match. Open … → Tricks to spend a point per ten scoring pokes in Distraction, Defence or Counter. The 12 choices retain the original three purchases. Open … → Scrapbook → Challenges for six permanent goals and a rotating local daily. The first daily grows a plant. Skipping a day costs nothing.
- **Review package.** On Windows with the licensed cache already staged, `pwsh -NoProfile -File rivalry/play.ps1 -Candidate` creates an isolated, unsigned debug export under ignored test output. Never share the source stage, cache, binary or private captures. The launcher checks 43 take hashes for 21 actions, carries notices and a separate profile into the candidate, and keeps the browser on the public effects. Use the normal `-ThreeD` launcher for owner playtesting.
- **Verification after A–F.** The combined headless and rendered runs passed at 450×756 and 900×504. They cover eight leads, interruptions, held inputs, shield bait, bash recovery, charges, a tied decider, save generations, old records, challenge rollover and purchases. The first landscape timing assertion did not recur in two isolated repeats. Single, Compare, Taunt and the four-size balloon drill passed. Fast passed 15 suites and 12 scenarios before the final hint and match-point presentation changes.
- **Rendered input.** Full-speed screen-guided WebGL mouse and simulated touch both finished 10–0 and bought the duck. The landscape reader initially missed the buy button because it counted the teal heading. Recalibrating the reader resolved that. A separate scripted native run showed the shield charge, deflection, stumble and poke. Direct Windows mouse practice via Godot checked settings, the 0–5 surrender, 0–1 lifetime score, rematch and Quit. Remote input missed the parries. These results cannot establish human difficulty or replay appeal.
- **Limits.** An earlier unsigned export started headless with 21 actions. Windows denied the subsequent executable launch. Its staged game opened through Godot with all actions loaded. Standalone launch, vibration and mobile permissions, physical touch, store update compatibility, signing and distribution remain open. No release or merge.

## Build 6.5 · Alpha 0.2.0 candidate

Owner approved A–G. Complete every batch before running checks. Keep the companion available in source and all prior saves intact. No merge or release.

Today the combined duel requires a lab project. Tactics spends its prediction and forgets it. Counters mostly follow blocks. The result screen cycles prize names. SaveStore and Customization start companion recovery automatically.

    A  retain bounded, fading side evidence across matches and prioritize fresh tells
    B  earn initiative with consecutive blocks, swipe into a wind-up to interrupt
       consume it on a real opening, let a wary opponent cover a predictable side
    C  signal pressure, confidence and rematch reactions through poses and short lines
    D  reveal earned looks and rank with immediate previews and personal records
    E  simplify cues, replace unsafe glyphs, respect still effects and mute
    F  boot directly into the duel using shared resources and the profile lock
       keep companion data dormant, save separate duel generations, retain test scenes
    G  prepare isolated app entry, upgrade, restart and export checks, then run them

Keep the existing eight sword directions even after a successful initiative strike. Avoid banking an input through pause or rewarding a neutral turn. Retain the old skill and achievement keys. Never start a second writer on a locked profile. Verify both orientations and regular play after the full implementation. Keep physical devices, platform signing, store metadata and distribution separate.

### Build 6.5 playtest journal

Alpha 0.2.0 is a review target on [draft #122](https://github.com/miguelxhubgitty/dont-touch-me/pull/122). Implementation 3cb2927, packaging fixes 4e36439 and 50a0814. The release catalog, signing and distribution are untouched.

- A–C. Tactics remembers a bounded side preference, spends evidence on a prediction and responds faster to a reversal. Three consecutive defenses earn a chance to strike first on an eligible wind-up. Swipe from outside into the blob on the arrow side. A cross marks the side he expects. His eyes, posture and rematch greeting react to pressure. A rush never removes one of the eight sword leads.
- D–E. The scoreboard now shows a rank, a personal best or a prize preview. Open the earned look directly from the result. The first win earns Pest. Ten clean hits still earn one trick point. The hint and arrow remain legible with motion reduced and sound off.
- F–G. Both debug and release scene overrides load `rivalry/app.tscn`. SaveStore takes the profile lease without loading, repairing or migrating companion records. Customization stays dormant. The app reads two generations of rematch data in that profile, leaving the isolated lab and companion profiles separate. A busy profile permits practice only. Use an explicit developer feature for older companion checks.

All seven batches preceded testing. The fast tier passed 15 suites and 12 scenarios. Separate processes passed lock contention, termination, recovery and migration. The new clean/upgrade check preserved both rematch slots, companion data, recovery copy, temporary write and settings across startup in both layouts. Nine desktop export tests passed.

Both rendered duel checks passed. Two browser lab matches used automated mouse and emulated touch against visible cues. Both won 10–0. Native scripted footage showed a win, a restart with the purchased toy, and a surrender. These results verify controls and persistence. Human difficulty and replay value remain open.

An old lab exclusion hid combat scripts during export despite successful editor launches. Removing that marker and resolving the flat scene script relative to its scene fixed the pack. The gate now checks compiled targets behind remaps as well as runtime readiness. The unsigned Windows resource ZIP booted with the source engine and its native library path. Standalone executable, licensed store packaging, device upgrades, physical touch and store review remain separate checks.

## Build 7 · The learning rival

Approved on the experimental draft. Keep the companion, Alpha saves, weapon geometry and actual deflection windows intact. Tactics._choose reserves eight sword leads even in a shutout. Duel.draw_hud shows the correct response after mastery. Tempo predicts a rush side, but the arrows disclose the prediction. Successful guards often lead to the next ordinary exchange.

    A  On match start freeze one of six proficiency bands. After normal finishes
       update bounded evidence from defense, timing consistency and the outcome.
    B  Retain recent side, rhythm, shield, skill and perfect habits. Spend a
       prediction before the next tell. Let a reversal beat a committed read.
    C  After a catch earn a limited counter. Free experienced rivals to change
       range. Keep the complete direction deck in fresh practice.
    D  Fade solutions as the player learns. Keep visible tells and persistent
       full assistance, slow mode and still effects.
    E  Stage fatigue, surrender, a false opening, sword-to-glove and balloon
       fakes with recovery before contact. Boasts create real openings.
    F  At 3, 6, 8 and nine apiece vary pressure, posture and combinations.
       Never grant points for a prediction or disable a purchased skill.
    G  Only after all batches, verify the real input paths, play styles, saved
       profiles, wrong guesses, accessibility, both layouts and regressions.

Preserve a neutral quit and prevent concession farming. Measure simulated beginner, matched, expert and spam strategies separately. The proposed 65–75%, 45–55%, 35–50% and under 20% targets guide balance research and never dictate outcomes. Keep human play, hardware and release approval separate.

### Build 7 playtest journal

Implementation 9c08f29 on the experimental draft. The companion and published builds are unchanged. Start the ordinary player launcher in an isolated profile. Open the pause menu to see his level. Settings → Combat hints → Always restores the explicit instructions independently of Slower play.

- A–B. Opponent.start fixes his level for one match. A completed win earns nine proficiency units, a loss subtracts nine. At least six parries with 72% defense add five. Consistent timing adds four. Each 18 units advances a level from Annoyed through Determined, Mischievous, Calculating, Ruthless and Nemesis. The stored value stays between 0 and 99. Quitting and conceding award no proficiency. Existing saves default to level one and Auto hints. Short memories of rushed replies, early blocks, shield bypasses and toy use complement Tactics.hunch.
- C–D. A catch can start a glove counter. Higher levels spend more exchanges changing range or chaining strikes. A perfect defense can still break the sequence. Regular play can trade sword slots for counters. Fresh practice keeps the eight-lead deck. Auto removes answer text first, then directions. Mistakes bring help back.
- E–F. A droop, white flag or exposed cheek precedes a reset and a committed sword wind-up. A partial sword draw can give way to gloves. A false throw never releases the balloon or enables its hit window. Pressure responds to the score at three, six, eight and nine apiece. No tier shortens a live defense window, reads an unfinished gesture to redirect an attack or awards the opponent free points.
- G. After completing all batches, fast passed 15 suites and 12 scenarios. The profile lock and legacy upgrade checks passed. Both layouts passed the rendered match checks, including bluff interruption, hints and the two-cut transition to boxing. Longer runs caught an out-of-range punch index after the second cut. Resetting the index on weapon change fixed it. Visual review caught a blade intersecting the floor, corrected by changing the bluff pose.

The lab supports `--verify --balance` after staging with `rivalry/play.ps1 -ThreeD -Check`. The final combat simulation completed 396 matches over eleven groups of 36. In the imperfect-aim groups the beginner won 30/36 at level one, the intermediate won 36/36 at level three and 34/36 at level six, and the expert won 36/36 at level six. Repeated center taps won 0/36. These scripted models know the correct gesture and the target position before adding error. The expert group faced 77 fakes against Nemesis versus 23 at level one, yet conceded only 71 points versus 65. The increase in variety is clearer than the increase in difficulty. Human win rates and the intended balance bands remain unverified. No release.

A browser match also exposed a triangulation error at the edge of the surrender animation. Skip subpixel flags and close only the outline, keeping four distinct corners in the filled shape. Both rendered checks now sample the full wave including its onset and disappearance.

## Build 7.5 · Heavy blows and rapid sword chains

Approved experimental revision. Duel.brace currently gives every cut Steel.WIND (0.81 s). Tactics.resolve gives one point per miss. A level can already change attack selection but cannot change preparation speed. Keep the existing cuts, perfect interrupts, assistance, saved progression and practice.

    Freeze speed at match start from level: 1.00 to 1.30 in steps of 0.06.
    Accelerate movement and ordinary preparation. Keep active defense, counters,
    fake resets and the slower play option readable.
    Schedule a visibly charged single sword blow at most 0/0/1/2/3/4 times.
    Space attempts apart. Allow a ready wind-up toy to interrupt.
    Miss -> two points, one mistake. Block -> extended unguarded opening.
    Preserve rescue, normal match point, score cap and the tied decider.
    Mark the opening of a chain with one effect showing the number of cuts.
    Move before the sequence. Alternate directions, building from pairs to
    longer strings. Deflect into a short redirect with no new full wind-up.
    Stop on miss, perfect block or a successful interruption.

Verify budgets, speed steps, live timing, readable tells, loss and recovery, interruption, pause, mouse and touch, both layouts and several rendered matches. Keep playtest records separate from real player data.

### Build 7.5 playtest journal

Implemented in d7cffcc on the experimental branch. Ordinary preparation and sidesteps get 6% faster per level, up to 30%. Live parries, feint resets, accessible timing options and earned rush time remain available. Follow-through takes 0.18 s before speed adjustment, or 0.36 s for an earned rush. The original full 0.81 s preparation plays once per sword chain. The slash count advances with each cut. A perfect defense stops the rest. Two inward chevrons warn of a heavy. Stop it with a ready toy or block for an extra 0.54 s to answer. One missed heavy counts once in the learning record. Heavy strikes stop at eight rival points.

In the first three screen-guided matches the automatic controller won 10–1 at level one, lost 8–10 at level four and won 10–9 at level six. Heavy blows and counterplay crowded out longer sequences. In 36 simulated expert matches with imprecise aim, Nemesis initially announced no chains over two. Reserving occasional sword turns brought that to 11 triples, 15 four-cut and 22 five-cut sequences. The simulation knows the correct response in advance and still won all 36. The 396 runs check behavior, not human balance.

After tuning, the same screen reader won 10–9 with landscape mouse and lost 8–10 with portrait emulated touch against Nemesis in the rendered Web lab. A missed heavy changed 3–3 to 3–5. Both Windows player layouts started. The duel checks passed headless and rendered in both orientations, covering speed, budgets, rescue, interruptions and the five-cut perfect break. Physical touch and human difficulty remain open. No merge or release.

## Build 7.6 · Sword direction and readability

Owner approved the six non-horizontal cuts on this draft. In 7.5 the loaded pose and swing in strokes.gd use unrelated wrist angles. In the recorded centered downstroke, the tip crosses 332 px horizontally at launch on a 1280×720 view, then the blade tilts roughly 34° from vertical at contact. An upstroke can start looking horizontal. Preserve both horizontal performances as controls.

    For a vertical or diagonal, put the weapon in the camera plane of that stroke.
    Match the loaded pose to the same path as the first active frame.
    Swing one rigid blade toward the lens with the guard leading.
    Continue past the player on a miss. Keep recoil and timing on a parry.
    Project the physical edge for gesture checks and guides.
    Compare tip and guard frame by frame against the last build.

Verify the angle at preparation, during the live window and at contact, forward travel, visible blade length, clearance, central aim from all three positions and alignment of gestures. Check combinations, heavy attacks, fake resets, both layouts and horizontal controls. Provide traced video and isolated interactive play. No scoring, difficulty, save or release changes.

### Build 7.6 verification · December 28

62ad781 aligns the projected crossguard and beveled tip from preparation through the active stroke. The swipe edge follows that same line. The rising diagonals start higher to clear the floor. Horizontal motion, attack clocks, combos, damage and saves retain the previous behavior.

At 60 fps, centered 1280×720 downstroke launch drift fell from 332 px to zero at measured precision. The blade was 34.3° off vertical at the previous deadline. Both verticals now stay upright and the four diagonals hold 45° within 0.02° from launch to contact in the matched portrait and landscape captures. The decoded first two swings matched Build 7.5 across all 330 frames in each orientation.

Godot 4.7.2 passed both rendered layouts, all three attack positions, gesture checks, counters, rapid chains, heavy attacks, interruptions, both player starts and fast (15 suites and 12 scenarios). The recorded Windows duel used scripted mouse input and ended 10–5. The traces show deliberate misses to include the follow-through. Human readability and physical touchscreen feel still need review. No merge or release.

## Build 7.7 · Edge-first grip

The owner chose B in the rendered comparison, with a hint of C during wind-up, for all eight attacks. Build 7.6 aligned six projected tip paths but left the blade face broadside. Its two horizontal cuts also tilted up at contact. In strokes.gd keep the existing shoulder arcs. Level the horizontal blade, align the cutting plane with each swing and keep the beveled tip on the swipe line. Allow the brass guard to clear the floor on the downstroke.

    Load with a 9° wrist turn, half the tilt in preview C.
    Ease into B by the existing parry opening, including redirects and fake resets.
    Keep the edge aligned through contact and the pass on a miss.
    Test the projected guard, actual tip and swipe line from every lane.

Check normal and heavy attacks, chains, interruptions, both orientations, mouse and simulated touch. Keep the timing, damage, progression, profile format and existing playtests intact. No merge or release.

### Build 7.7 verification · December 28

b0051ca implements the preview choice. In strokes.gd, grip rotates the cutting edge and accounts for the offset tip. Level keeps the horizontal hand arc level in the player view. In duel.gd, screen_point projects the swipe target from that geometry. Check_duel now checks the actual blade plane as well as the projected path. The old path tests alone could pass with the broad face toward the player.

At first a flank attack left 7.9 logical pixels to the edge in portrait. Bringing the starting hand inward left 14.8. The upright guard also brushed the landscape score dots on the upstroke. Lowering that sweep and shortening its lunge cleared the score without changing the attack clock. The downward grip clears the floor.

Passed rendered Godot 4.7.2 checks for all eight attacks from three positions in both layouts, mouse and simulated touch, feints, chains, heavy blows and interruptions. Both isolated Windows profiles launched both ways. Fast passed 15 suites and 12 scenarios. The paired 60 fps video shows scripted poses and intentional misses. Physical touch and human feel await review. No merge or release.

## Build 8 · First fight and rematch

Owner approved 8A–8G on the experimental draft. Keep the 7.7 grip, scoring, unlock costs, save format and quiet room. No additional weapon, no merge, no release. The Windows first visit had no actionable entry cue. A hands-off loss surfaced rank, points and a daily goal without teaching a successful return. A screen-driven touch run reached 10–4. It could poke the same side repeatedly, but a shield did catch it. The skill point opened the full tree immediately. Do not draw human balance conclusions from automated inputs.

A. Duel.draw_hud and press. Let a fresh visitor watch uninterrupted first. If they hesitate or miss the body, briefly show how to provoke him. Teach the first block while watching the actual glove or sword, then mark the opportunity to poke. Remove guidance as soon as learned. Give the correct retry advice after a shutout.

B. Duel.drag, deflect, resolve and player_weapon. Distinguish an early stroke from a bad angle, a live parry from a scored return and a multi-cut block from a free opening. Keep contact feedback near the action. Preserve attack clocks, valid swipes, earned riposte, interruption handling, mute and still effects.

C. Attitude, duel and scraps. Use the existing face, poses, remembered side and score for short reactions to reads, reversals and returning opponents. Let the player see when a habit worked against them. Never announce a fake or displace a live cue.

D. Opponent, tactics and scheduling. Compare novice, repeat, varied and accurate styles. Prefer an earned, visibly committed read to artificial points or smaller reaction windows. Keep the first match learnable, relief available, every plan answerable, and the practice deck complete. Keep difficulty between matches and preserve skill advantages.

E. Scraps, challenges and tricks. Highlight the concrete achievement, show what a point buys and explain how to use it. Give the next match a clear purpose. Respect Later, repeated taps, pending points, quiet effects, failed writes and the fully learned tree. Do not change the economy.

F. Test real layout and gesture paths on Windows and available touch targets, including pause, resume and resize. Exercise upgrade, new saves and fresh standalone launches in disposable isolated profiles. Keep the installed application and actual save folders untouched. Distinguish emulators from hands on glass.

G. Audit the draft, packaging dependencies, compatibility and remaining sign-off for Alpha 0.2.0. Give the owner an isolated combined playtest. No production signing, deployment, release build or publication.

    For each stage, play the rendered game and refine the observed issue.
    During play prefer the active gesture over commentary or notices.
    Commit an exchange only through the existing resolution and save paths.
    After a match explain its outcome and offer rematch or rest.
    Before handoff check the final staged code, both layouts, fast tests and CI.

Human targets remain four of five newcomers blocking by swing three and explaining a point, and at least three choosing another fight. Leave those unscored until observed. The detailed implementation and verification log for this experimental branch stays here to avoid concurrent release and companion documentation edits.

### Playtest journal · December 29

Implemented on [draft #122](https://github.com/miguelxhubgitty/dont-touch-me/pull/122). The approved eight sword grips and trajectories are unchanged. The duel is the ordinary player entry on this draft. The old companion data stays separate.

- **8A · 524e52a.** After 3.6 seconds of hesitation, invite the first poke. A miss on the floor can recall the hint. The first return gets a target. A shutout gives an action the player can try.
- **8B · 977c91e.** A valid stroke could clip the visible glove but miss its smaller input circle. A short first segment could also cross it before meeting the minimum length. The visible rim now counts, with contact retained inside the same live stroke only. The player gets separate feedback for being early, blocking and scoring. A chain still requires another block.
- **8C · 7e524ba.** The blob glances at a covered cheek, reacts when the other cheek gets poked and comments on the previous duel. Live gestures take priority. No written warning gives away a fake.
- **8D · b0d2ccf.** Experienced opponents can commit to a repeated side before a punch. A read can be baited. Preserve the original perfect break and relief rules. An early tuning attempt suppressed too many bluffs, so the final pass kept feints and held the commitment through a weak lean.
- **8E · 479c0a0.** The first ten scoring hits offer three illustrated tricks and a preview of how to use the chosen one. The player can save the point and return to the full tree. Results show the achievement, available points and progress to the next one. No changes to costs or the save schema.
- **8F · 2dd4885, 2c529dc.** The emulator exposed a disappearing slash that could fail to triangulate. Use one vertex per tip, tip-relative coordinates and fewer segments on very thin tails. The same sweep went from 24 failures in 106,356 cases to zero. Grouping floor seams reduced draw calls from 43 to 25 in portrait and 48 to 25 in landscape, with identical room captures. Protect the miss caption from vertical trails. The slower-play suggestion now appears once, on the second consecutive miss at normal speed.

### 8G · Alpha 0.2.0 readiness

Windows player profiles launched in both orientations. For an ordinary duel use the launcher above. To try a high-rank match use the separate Nemesis fixture in the private playtest. A new named profile in a fresh checkout starts from the beginning.

- Godot 4.7.2 rendered checks at 450 × 756 and 900 × 504 covered the eight cuts, boxing, chains, heavy hits, bluffs, water, interruptions, skill purchases, outcome and replay. Also ran the isolated desktop player with mouse input, and screen-driven mouse and simulated touch playtests in the local browser lab. Store Web packaging remains unverified.
- A 540-match simulated comparison used known attack positions and assumed reaction delays. At the top rank, repeated cheek returns were caught 15 times over 36 matches. Choosing the exposed cheek avoided all 15. Both approaches won 33 matches, with 174 versus 153 points conceded. There is a reason to change aim. Human challenge and replay appeal remain open.
- In a private Windows debug export, two profiles launched independently. A competing process could not save to an occupied profile. Reopening after exit succeeded. Quit at 2–0 kept both blocks and hits with no result awarded. Both layouts preserved six test files byte for byte, including two save generations written by the 0.1.2 store, an interrupted write, preferences and two rematch slots.
- A separate Android debug package on a disposable emulator exercised tap, swipe, pause, rotation, resume, cold start and in-place QA updates. A screen-driven 10–4 win banked a point. Buying Wind-up Duck and reopening the game allowed an interruption and a counter. A normal-speed 10–7 win reached Long parry. Both slot hashes survived the final QA update. In landscape a 10–1 win promoted the test profile to Challenger. It held 40 hits, 44 blocks, the three starting skills and one banked point. The emulator recompiled a cached shader and briefly showed a partial frame on rotation. Check timing, touch, rotation and audio on actual devices.
- The fast tier passed 15 suites and 12 scenarios. The packaging unit run passed 68 checks and skipped two that require prior real release artifacts. No release suite, final typography, production signing or uploads.

**Before a release decision** observe the five newcomers above and review challenge on actual devices. Verify the upgrade from a real installed Alpha on each supported platform. The private QA sound cache has 43 takes for 21 actions. The ordinary export workflow checks duel resources but does not stage that cache. Review the intended sound bank, rights and notices and verify the actual packaged actions. The current catalog and listings still describe a previous Alpha, and the content questionnaire says there is no combat. Review combat disclosures, screenshots, privacy text, release numbers and channel requirements on the authorized release path. The draft remains open.

## Build 8.5 · Nemesis learns a habit

Owner approved A–E on the experimental branch, December 29. No release work. Keep the eight approved sword trajectories, lower bands, hit geometry, pause and recovery, slower play, skill economy, saves and existing weapon set. Isolate the new choices to the top opponent band in mixed duels.

Nine normal-speed rendered games on Build 8 used screen-driven inputs. In two of them, repeating the same two mouse strokes deflected all 26 live sword cuts across all eight directions. Simulated touch was less successful. Of 98 sword exchanges, only two used an explicit feint and none ended in a punch. These are observations of input strategies. Human difficulty is still open.

- A. In duel.gd a full wrong-angle crossing advises another attempt. Remember repeated pairs of deliberate, different strokes on completed sword defenses. A single correction or a small movement should never summon a counter. On a suitable later turn he can show the sword, pull it away with a delighted expression if fooled and jab. Tap his glove to beat it.
- B. In prepare, reserve_chain and charge currently take priority over read_defence. Give an earned read a bounded chance to take the lead before those reservations. Reuse the existing feints, short weapon transitions, shield and gesture responses. Commit before the tell. No stacking an extra blow onto a five-cut chain.
- C. In brace all heavies currently add 0.63 seconds. Give the charge two visible rhythms, one direct, one with a held crouch. Preserve the two-point warning, caps, late-match protection, recovery, and live window.
- D. At present a wrong angle can still earn a perfect and break a combo on the same cut. A corrected block remains a block. Reserve gold, combo breaks and the perfect-related skills for clean timed parries. Do not spend a skill on a disqualified correction.
- E. From eight apiece, a recent repeated cheek or defensive habit should matter on the deciding exchanges. Reuse the visible guard, bluff or follow-up. Leave a real opening for a switch, a clean perfect or a player who waits for the committed move.

```text
on qualifying sword contact
    remember a substantial wrong approach for this cut only
    if a later contact succeeds, block and remember the completed pair
    award a perfect only for an eligible clean response at the usual timing
before the next exchange
    respect recovery, prior commitments, practice and cooldowns
    if a repeated pair is due, prepare sword decoy into tap-only jab
    otherwise consider a last-point cheek read or a learned sword response
    otherwise use normal attack selection and vary the heavy preparation
on pause or resize
    re-cue the same decision without charging twice or treating lost input as a habit
```

Check clean and corrected blocks, skills, misses, counterplay, both inputs, both layouts, varying charge timing, rotation and rematches. Compare repeat vs aimed approaches on the same seeds, inspect rendered games at normal speed and check the Windows player independently. Report scripted, desktop and physical-device evidence separately.

### Build 8.5 playtest journal

Implemented in `8617863` on the experimental branch. The [opponent](../rivalry/three/opponent.gd) keeps three completed sword responses in match memory. Two similar pairs can invite a false sword draw into a jab. Both axes must match, in either order or direction. A miss clears the samples. Another sword exchange must separate the gloves and two turns must separate bluffs. The mandatory first throw and relief still take precedence. A learned blade fake or punch finish can replace a scheduled attack. The decision precedes the windup.

On heavy attacks, the quicker preparation adds 0.45 seconds to the windup clock. The held one adds another 0.36. The first choice considers eager responses, then the two alternate. The visible warning, existing rate multiplier, two points and live blade motion stay intact. A correction still blocks. Only a clean response can earn gold and cut a combination short. At eight points each or above, two recent taps on the same cheek can outweigh an older preference. His glance and guard advertise the bet. Switch sides to beat it.

**Tuning.** Initial testing showed two repeatable problems. Long, parallel swipes across the middle slipped through the contact filter before the blade arrived. And even after a full combo of identical corrections he sometimes had to wait another turn because he had just boxed. Observe the live stroke separately from resolving real contact, and let a full sword exchange be enough separation. An ordinary single correction does not provoke a jab. In a Windows match the rush reminder hid a perfect combo break. The status now keeps the result and reminder together.

**Rendered playtests.** Three Windows mouse matches ended 10–2 in landscape and 10–4 and 10–3 in portrait. The input tool needed 0.09× then 0.12× engine speed for individual gestures. The first match exposed the hidden parry result above. After restarting in portrait the first win and Long parry were present. A rematch kept Perfect timing. The final record showed three wins, 30 scoring hits and 46 blocks. After a focus pause the same hook resumed at 6–3.

Fifteen separate real-time matches used screen-driven mouse or simulated touch in a local rendered Godot test. Four exploratory games preceded the change in spacing after boxing. In the next seven, the input driver won five and lost two, three games by a single point. In one loss it parried all 28 sword cuts. A guarded tap at 8–8 invited a boxing counter. After a five-cut comeback to 9–9, a sword-to-hook finish won it for the blob. The driver missed many balloons by waiting for a hint. In the last four it watched the balloon instead, returned eight of eight and went 3–1. On the final code the repeated pair caught 17 of 17 cuts by mouse but just seven of 16 by simulated touch, across different layouts and attack sequences. No physical touch inference.

**Checks.** The [input checks](../rivalry/three/check_rival.gd) and rendered cues passed both layouts. The 540-match balance check, 15 fast suites, 12 scenarios and two-launch upgrade fixture passed. A separate local comparison ran 36 seeded games per strategy on each version. The fixed pair lost its incidental gold breaks (184 to zero), so it faced more cuts and conceded 185 points instead of 118. With otherwise precise play it still won all 36. Clean late timing retained all 216 of 216 perfects. A player who recognized the new jab stopped 23 of 23 by tapping. An early windup gesture alone cannot disqualify a clean live parry.

The repeated mouse strategy remains strong. Keep the correction window until physical touch, human difficulty and the newcomer checks above can be reviewed. The eight approved swing paths, save format, skill prices and ordinary progression are unchanged. This is a playtest on [draft #122](https://github.com/miguelxhubgitty/dont-touch-me/pull/122). No release work.
