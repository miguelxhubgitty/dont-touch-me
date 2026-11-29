# Don't Touch Me — Art Bible

Visual reference for owner review, based on the established game and the November 25, 2026 game design. Runtime baseline: `68938b8`. Existing artwork and approved motion are the reference. Open decisions below need their own approval.

## Start with the blob

| Resting silhouette and face | Hiding performance |
| --- | --- |
| <img src="release/assets/screenshots/google-play/01-calm.png" width="225" alt="Dark rounded blob, two white oval eyes, pale ground shadow and warm background"> | <img src="release/assets/screenshots/google-play/04-hiding.png" width="225" alt="Warm cardboard box with two white eyes peeking between its flaps"> |
| Two light eyes and a small, soft ground shadow are enough to make the blob read. Its silhouette is low, rounded and gently irregular. The resting face has no mouth. | The eyes retain the character's identity when most of the body is hidden. The box, flaps and small deadpan caption carry the gag. |

These archived gameplay captures establish composition and character readability. Use the matching finalized release assets for store work. See also [annoyed](release/assets/screenshots/google-play/02-annoyed.png), [angry](release/assets/screenshots/google-play/03-angry.png) and [sleeping](release/assets/screenshots/google-play/05-sleeping.png).

## What to preserve

| Element | Established treatment |
| --- | --- |
| Shape and proportions | Use the [body texture](assets/blob/body.png) as the resting silhouette reference. Keep the body visually unified during deformation. Eyes are independent and follow the body while still blinking, looking and changing expression. |
| Palette | [Controller color anchors](scripts/blob.gd): ink `#202124`, warm paper `#F6F2E9`, eye white `#FFFDF8` and muted warm gray `#AAA395`. Cardboard uses warm tan, with `#C6A77E` as its base. Yawn pink `#D98E9A` is an approved local accent. These anchors describe existing uses, including roles with opacity. |
| Space and grounding | The plain warm field leaves room for posture, movement and pauses to read. The blob rests near the horizontal center over its faint oval shadow. Wider layouts extend the field and preserve proportions. See the [rendered landscape example](docs/testing/manual-landscape/1920x1080.png). |
| Acting | The blob stays cute even when irritated. Eye shape, gaze, posture, timing and occasional deadpan text communicate that it has wants and boundaries. Small movements matter during rest. Larger ones serve a specific reaction. |
| Type | Development uses Godot's fallback font. The approved release treatment uses Space Grotesk for title and sleep marks and complete-phrase Ink Free artwork for handwriting. See the [release typography standard](BRANCH_WORKFLOW.md#release-typography-standard). |

## Motion references

### Palette and expressions in context

These existing images show the palette on the character and in the scene. The hex values above are the exact source swatches.

| Ink silhouette | Paper, eye white and muted accents | Annoyed | Angry | Sleeping |
| --- | --- | --- | --- | --- |
| <img src="assets/blob/body.png" width="130" alt="Ink body texture"> | <img src="release/assets/screenshots/google-play/01-calm.png" width="130" alt="Warm paper background, white eyes and muted introduction text"> | <img src="release/assets/screenshots/google-play/02-annoyed.png" width="130" alt="Annoyed expression in gameplay"> | <img src="release/assets/screenshots/google-play/03-angry.png" width="130" alt="Angry expression in gameplay"> | <img src="release/assets/screenshots/google-play/05-sleeping.png" width="130" alt="Sleeping expression and sleep marks"> |

### Approved animation previews

| Stretch | Humming · V3 Soft Squint | Recoil | Puffer-huff | Yawn · pink accent |
| --- | --- | --- | --- | --- |
| <img src="docs/art-references/stretch.gif" width="160" alt="Stretch and complete eye closure"> | <img src="docs/art-references/humming.gif" width="160" alt="Humming with shallow white arches"> | <img src="docs/art-references/recoil.gif" width="160" alt="Startled Recoil and recovery"> | <img src="docs/art-references/puffer-huff.gif" width="160" alt="Puffer-huff contraction and quick inflation"> | <img src="docs/art-references/yawn.gif" width="160" alt="Approved Yawn with pink opening and peak shudder"> |

Stretch, Humming and Puffer-huff use the final refinement captures. Recoil uses the unchanged milestone capture. Yawn uses the owner-approved smaller-mouth shudder preview. These are original review GIFs copied byte-for-byte.

Use pose-to-pose motion with intentional spacing. Let anticipation and contrast set up expressive movement, give a readable pose time to land, and let squash, stretch, overshoot or settling support the action where already established. Idle breathing stays subtle. Existing authored work uses a 30 FPS timing reference with continuous Godot interpolation.

| Performance | What to compare |
| --- | --- |
| [Stretch](plans/stretch-refinement.md) | The base stays grounded as the body grows taller and narrower. The eyes fully close at the held peak and reopen during relaxation. |
| [Humming](plans/humming-refinement.md) | Three gentle bobs with subtle sway. The shallow white V3 Soft Squint arches belong to Humming. Return to ordinary eyes on completion or interruption. |
| [Recoil](plans/recoil-reaction.md) | Quick compression toward contact, a startled jolt away, wide eyes and recovery. Near an edge, travel shortens while the direction and acting remain legible. |
| [Puffer-huff](plans/puffer-refinement.md) | Uniform contraction sets up the rapid inflation and attached spikes. Brief hold, then retraction and recovery. The visible inflated body is touchable. Spikes are visual only. |
| [Yawn and sleep](plans/idle-stage-2.md) | Approved Yawn: 1.98 s, pink borderless mouth, proportion and fixed local width from the final reference, and a 0.5 s whole-body shudder at peak. The face follows the silhouette. The ordinary face returns without a mouth. Existing sleep stages let the active idle finish before handing off. |
| [Sleep eyes and Yawn interruption](plans/animation-polish-stage-3.md) | Stable closed-eye read during sleep breathing. A poke during Yawn starts the reaction immediately while a short startled-blink overlay closes the mouth, blinks and restores the focused expression. |

The [scene](scenes/blob/blob.tscn), [AnimationPlayer renderer](scripts/blob_animationplayer.gd) and [controller](scripts/blob.gd) are the current implementation references. The controller owns timing and movement. The authored and procedural renderers should agree on the visible body and touch area. Use the current render and the latest approved plan when an older preview differs.

## Source and reference inventory

| Evidence | Location and status |
| --- | --- |
| Runtime art | [Body texture](assets/blob/body.png) and [blob scene](scenes/blob/blob.tscn). The body is shared across poses. Eyes, mouth, shadow and props are drawn separately in the game. |
| Adobe source provenance | The Illustrator master `blob-idle.ai` is the editable source for the runtime body. The [integration review](https://github.com/miguelxhubgitty/dont-touch-me/pull/12) records the move to the current one-texture renderer. Use the game for final movement reference, especially for JUMP, which had earlier auditions. |
| Approved Yawn review GIF | [Yawn preview](docs/art-references/yawn.gif) and [Stage 2 approval record](plans/idle-stage-2.md). Earlier auditions are historical. |
| Icons and promotional material | [Vector icon](icon.svg), [master store icon](release/assets/icons/master-1024.png), and [capture provenance](release/assets/README.md). The feature graphic is promotional. The portrait screenshot set is captured gameplay. Device-sized reference files should be identified by actual capture provenance. |

Keep editable masters and approved artwork read-only. Compare proposed changes in the actual game at the same viewport, pose and phase, with a static frame for silhouette and a motion comparison for timing when relevant. Review authored and fallback paths when the change affects both. Use the release workflow for new storefront artwork.

## Artistic decisions still open

The owner endorsed the overall game direction in `GAME_DESIGN.md`. The current blob and its visual acting are the starting point. The following visual specifications remain undecided.

| Area | Decision for a future art review |
| --- | --- |
| Home, furniture and objects | How much of the currently open frame the room occupies. How object scale, silhouettes, layering and placement keep the blob and its actions readable. |
| Clothing, accessories and modular anatomy | Attachment points, how pieces follow squash and stretch, layer order, and which poses or forms require bespoke variants. |
| Other forms and characters | Which visual cues carry the blob's identity across forms and which can change. Character designs and production scope remain open. |
| Mood, energy and relationships | Which states read through posture and eye acting alone, and when a secondary visual cue would add clarity. Aura shapes, colors and intensity are undecided. |
| Handbook, stickers and onboarding | Page layout, illustrative style, and how discoveries and unknown entries are visually distinguished. |
| World and stories | How the shop, home, maps and more dramatic scenes differ visually while staying coherent with the character. No world palette, environment treatment or final layouts have been selected. |

Record newly approved art decisions with their source reference and approval status. Keep exploratory art identifiable as such until approved.
