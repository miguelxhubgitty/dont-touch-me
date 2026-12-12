# Continuity across character poses

Owner approved this presentation pass on 12 December 2026. Base 838aa4c. Progression, reaction selection, movement, relationship and observation timing stay unchanged.

## Current behavior

Blob._update_pose returns early on walking and some effects. The authored renderer then samples Breathing, sometimes using independent eye tracks. Sleep changes renderer. SpatialMovement resets direction and stride on a new walk. Relationship.apply_expression and the room activity routines can overwrite the last pose at phase boundaries. Both the contact silhouette and worn sprites must still follow the displayed pose.

## Method

    Evaluate gameplay and sample the existing tracks normally
    Detect an edge between two kinds of motion, expression or direction
    Capture the outgoing visible local pose once
    Ease only discontinuous local channels into the moving target
    Use the result for art, accessories and the displayed touch silhouette
    Send optional phase and contact markers independently of rendering and redraw

Leave ground coordinates, depth scaling, jump height and collision solving with their owners. Use a short pickup for pokes, longer settling for rest, and retain deliberate beats within each action. Retain the immediate occupied-bed startle and the existing Yawn mouth. Reset stale blends on seeks and never advance a blend on a repeated sample.

[David Bollo’s transition technique](https://www.gdcvault.com/play/1025331/Inertialization) and [Holden’s offset examples](https://theorangeduck.com/page/spring-roll-call) suggest carrying residual pose differences into the incoming movement. [Kao et al.](https://people.csail.mit.edu/dkao/pdf/3613904.3642656.pdf) motivate keeping the player’s action and the response closely linked. Use a short bounded correction with the existing manual animation clock. Avoid crossfading whole sprites or delaying hit responses.

## Acceptance

Compare the same deterministic stimuli on both render paths in portrait and landscape. Measure pose discontinuities around phase edges. Exercise all reactions, sleepy idles, bed and floor wakes, movement, contact, the five autonomous activities and interruption. Check exact movement timing, cue counts, rendered shape and touch behavior. Keep the separate first-tune and audio branches compatible.

## Implementation and evidence

Implemented for review in [10a0ae0](https://github.com/miguelxhubgitty/dont-touch-me/commit/10a0ae0). The room adapter samples the existing motion first and makes a short smoothstep transition from the last displayed local pose to the moving target. A new interruption takes the current blended pose as its source. The response window is 90 ms into reactions, 135 ms on travel changes and recovery, 180 ms across routine or expression changes and up to 270 ms on natural waking. The approved startled wake and startled yawn keep their own timing. A seek or resize discards an obsolete pose. The controller never holds a reaction, delays movement or advances the game clock.

[Pose composition](../scripts/pose_continuity.gd) keeps the procedural outline, wearables and pointer transform together. The authored path uses the actual visible node transform. The sleep handoff already bridged the renderer change, so it remains responsible for sleep entry. Added an initial exhale, gradual sleep marks and a mattress arc with zero vertical speed at its ends. Reading now returns the gaze along the page. A restart between strides picks up the remaining hop. Walking out of a hum or yawn releases the expression over the first step.

### Audio contract

The actor emits `animation_marker(cue: StringName)` from the game clock. [Marker definitions](../scripts/animation_markers.gd) cover walk and dash steps, bed arrival and departure, natural wake, contact and withdrawal, pages, puffs, sips, crumbs, needles, rolling yarn and zoomies. Playback remains a separate responsibility. Use either a marker or an existing observed beat per event. Keep the original poke, idle voice, jump and sleep-entry triggers. A pet ending can be an interruption. Never interpret it alone as a positive response.

### Checks on Windows

[The isolated fixture](../tests/pose_continuity.gd) runs through `python -B tests/check_discovery.py <Godot console executable>`. It samples 41 named cuts per run at 60 Hz and exercises every reaction duration. In a real window the optional DTM_CONTINUITY_FRAMES directory and DTM_CONTINUITY_SHOTS comma list select 30 fps PNG sequences. The owner comparison uses the same stimuli against 838aa4c with the new display and cue assertions omitted on the old build.

| First step at an edge | Base | Revised |
| --- | ---: | ---: |
| Stretch to walk, length of scale-vector change | 0.5859 | 0.0246 |
| Reverse walk, local gaze displacement in px | 24 | 1.01 |
| Portrait dash to landing, local lift change in px | 10.98 | 0.46 |
| Landscape dash to landing, local lift change in px | 7.56 | 0.32 |

These are single-step measurements, not reductions in the full range of motion. The rendered review used Godot 4.7.2, OpenGL Compatibility, both character paths and both orientations. Fast, animation and discovery integration passed. After the final face adjustments, repeated the four rendered fixtures and eight affected suites. Also tested two isolated fixtures against the temporary combined source with #113 at 151849e. No combined audio mix, physical device or macOS claim.
