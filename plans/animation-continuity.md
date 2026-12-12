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
