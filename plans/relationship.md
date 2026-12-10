# Annoyance, trust and affection

Completed and owner-approved for integration in [PR #103](https://github.com/miguelxhubgitty/dont-touch-me/pull/103). The milestone runs in the isolated combined source-run playtest. M4 design review follows.

## Baseline and intent

The early direction calls for a cute character with the freedom to be affectionate, defensive or comically hostile. Keep the original silhouette, poke hit path, four annoyance reaction pools and temporary decay. The current companion already requires zero annoyance before a duet, while Humming requests use separate eligibility. The HUD still creates the developer meter, but the redesign moved it to an eight-unit strip at the bottom edge. Restore it as a labelled diagnostic within the safe HUD area.

Keep the relationship readable through behavior. No numeric trust display, new menu, rewards for provoking a reaction or loss of trust while away.

## Play

**Approach gently** is a small room action. Mouse clicks, touch releases and keyboard focus use the same deliberate steps. Pressing **G** when there is no menu or active dialog starts an approach and focuses its controls. The player waits 1.8 seconds outside the blob's space, then chooses **Move closer**. A small marker advances over 0.9 seconds. On arrival the blob looks toward it. The player always has **Give space** or Escape. Normal clicks and taps on the blob keep their existing poke behavior even during petting.

The blob can ask for room immediately. Sleep, waking, movement or irritation can make it unavailable. A benign idle already in progress can finish while the player waits. The player has up to 18 seconds to answer a cue. The first successful slow approach is remembered. It becomes comfortable with petting after that approach and one distinct experience: explicitly giving space when asked, discovering Personal Space, or finishing a duet with a reply. Only the relationship-specific facts are newly stored. Personal Space and a finished duet are read from their existing durable records. Waiting, repeated pokes, abandoned duets and repeated use of the same action add no progress. Early curiosity can end in **That’s close enough**. Honoring a refusal has a short on-session pause before another approach. Petting is available on a later calm opening and only by explicit choice.

Any positive annoyance blocks petting and the existing duet offer and acceptance rules remain in force. The new proximity gesture permits initial observation up to the configurable low-annoyance cutoff of 9. While mildly irritated the blob can watch without welcoming closer contact. Above the cutoff the blob asks for space right away. Repeat Humming invitations above that cutoff give the same space cue. Natural discovery, sleeping, learned preferences and the Nightcap receipt keep their existing paths. Pokes affect immediate willingness while long-term trust stays intact. Calm eyes, a subtle ground tint and plain language make the distinction visible in muted play.

At high comfort the blob can look toward the player and invite one closer visit in a session, after a quiet opportunity at least 27 seconds into the visit. It still yields to rest, movement, tutorial prompts and established companion cues. A mutually accepted gentle pet uses relaxed eyes and a brief lean for 1.8 seconds. Affection is derived from comfort and present conditions. No separate affection or visit timers persist. Poke, movement, a menu, editor, sleep, focus loss, resize, observation mode or Escape can end contact. Furniture and wardrobe use the same save and visual ownership as before.

Passive discovery notices leave the approach available. Interactive guide prompts and active duets keep their priority. An eligible voluntary welcome is checked before a new duet offer when both are due. Following a refusal, the approach button reads **Try approaching again**. The affectionate pose eases from a subtle consent lean into a clearer lean and squash, then returns to idle within the existing contact and recovery windows.

## Implementation order

1. Restore the developer diagnostic. Leave the reaction tier math and persistence untouched.
2. Use a small versioned relationship section to store two booleans. Derive comfort from the confirmed slow approach plus the saved boundary action, Personal Space receipt or completed duet. A failed commit keeps prior progress and explains the refusal to save.
3. Use one in-room gesture controller and existing pose variables. Connect the existing HUD, Help, Handbook Preferences, annoyance eligibility and activity arbitration through their current owners. Keep source-run activation within the same isolated-profile gate as the other review features.

```text
on approach -> refuse if resting, busy or asking for space
            -> wait at a distance -> deliberate closer action -> recheck availability
on close    -> durably record the first calm approach
            -> invite contact only if comfortable at the start and currently calm
on refusal  -> player gives space -> durably record that fact once
on pet      -> explicit request + current permission -> brief contentment
on poke     -> cancel relationship gesture -> original hit/reaction pathway
on restart  -> load confirmed facts and existing progression -> begin in the normal room
```

## Continuity and review

Keep the authored and procedural renderers on the same pose, leave sleep and the furniture scheduler in control, and preserve prior saves. Future clothing and object preferences can contribute known facts when their interactions earn meaning. Additional gestures can use the same request, permission and withdrawal pattern. Anatomy or transformations need their own fit and animation work. Excursions, shared games, competitions and adventures may read established comfort or share durable memories through their own scoped designs. Fictional economy rewards must retain meaningful uses and atomic one-time receipts. None of those features is part of this milestone.

Verify exact tier boundaries, opt-in and refusal cues, one-time facts, missed and accepted pokes, recovery, focus and room transitions, both renderers, and cross-launch compatibility. Use keyboard, mouse, simulated touch and muted play in portrait and landscape. Distinguish functional evidence from owner and unfamiliar-player assessments.

## Combined Windows playtest

```powershell
pwsh -NoProfile -File tests/playtest.ps1 -Feature handbook -Spatial -Relationship -Fresh -ProfileName relationship-owner -Orientation portrait
pwsh -NoProfile -File tests/playtest.ps1 -Feature handbook -Spatial -Relationship -ProfileName relationship-owner -Orientation landscape
```

Run from the relationship checkout. The second command reopens the first profile. Choose a different profile name to start fresh again. Meet the blob or skip the Store, then complete or skip the guided discovery prompt if it is open. In the room, choose **Approach gently** or press **G**, wait for permission to move closer, and respect the cue to give space. Try again at a later calm opening to see the difference. Handbook Preferences describes established comfort. The companion still has its own timing. [Rendered playtest and screenshots](../docs/art-references/relationship-playtest/README.md)
