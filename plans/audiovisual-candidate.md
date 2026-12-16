# Combined Windows audiovisual review

The owner provisionally approved the #115 selections, levels, fireplace and intermittent music for this playtest. Source snapshots are #113 at 151849e, #114 at f58ee96 and #115 at 04c7467. No integration into main, release or M4. Original character voices require a separate design. The gameplay loop remains under owner review.

## Audit and intended behavior

RoomSound polls several beats already measured by AnimationMarkers. A zoom dash can trigger both walk and zoom steps. Polling also ticks knitting needles while the blob watches the yarn. RewardReveal starts a synthetic answer independently of the receipt observer, even when a presentation was delayed. Snack.step increments on every frame past half a bite. The previous count test misses the missing chews.

    For a distinct contact emit one marker on the pose clock
    Route it through RoomSound and its existing gates, rate limits and voice pool
    Use pointer travel for rub strokes and require consent for a happy end
    At the visual reveal play one earned cue or the generated fallback
    Suppress receipt and menu duplicates, stop the reveal on close or loss of audibility
    For each bite, count only the midpoint crossing and then chew

Check three alternating bite and chew phases and three separate crumb bursts. Exercise real contacts, interruptions, UI priority, optional banks, reduced motion, mute, focus and music holds in isolated profiles. Verify the first-tune result, item use and return. No new progression rules.

## Licensed audio export plan

The default public checkout and CI must work without the archives. Keep source archives, converted takes, import sidecars, test recordings and compiled packages out of Git. Never upload those materials to public CI. Use the verified local importer and existing provenance manifest. The two packs name Spaceyyy in their included licences. Reconcile any conflicting catalogue attribution before shipping.

1. Keep routine exports on clean, unprovisioned checkouts. Current presets collect all resources. Omitting the room bank JSON alone does not exclude imported OGG resources or optional contact takes referenced through blob_events.json. Before exporting from a provisioned tree add explicit licensed-folder exclusions to ordinary presets and inspect the actual package. No preset changes or exports in this pass.
2. Only after separate release approval, stage a private build on an approved machine. Verify both archive hashes, the importer manifest and each converted hash. Stage only allowlisted runtime audio, never archives, import receipts or loose library folders. Add the room bank to the approved private preset, include referenced runtime resources and both suggested credits in notices. Review the target platform's distribution and extraction risks first, especially browser downloads.
3. Inspect package contents against the allowlist, verify no source bundles, loose library files or debug material, and prove the unlicensed control package excludes the bank and takes. Test muted and audible launches, sliders, focus, compression and streaming on the intended device. Require owner release signoff independently. No automated publication.

## Review status

Implemented in [9047eb3](https://github.com/miguelxhubgitty/dont-touch-me/commit/9047eb3) on the separate integration branch. Run `pwsh -NoProfile -File tests/playtest.ps1 -Feature player -ProfileName Audiovisual` from a provisioned Windows checkout. The speaker starts muted. Enable it for this visit. The same command resumes this isolated profile. No time acceleration, debug controls or free inventory.

The Humming milestone plays achievement at the bloom 0.27 seconds into the presentation. Earned items including the duet table use reward.reveal. Reduced motion plays immediately. The original synthesized answer remains for missing licensed cues. Closing the result stops its voice. The room music yields while a result is open. Contact markers replace parallel polls, including the two sip peaks and nine audible stitches in the standard yarn routine.

The original snack failed with the three counts all in the first bite. The regression now requires alternating phases and midpoint contacts during bites one, two and three. Both character renderers passed, including a separate interrupted snack and successful retry in the Windows mix probe.

Passed locally on Windows with the verified packs installed. Fast ran 15 suites and 12 scenarios, audio ran 11 suites, and the discovery integration covered fresh and returning players. Before provisioning, the room sound, animation cue, continuity and first-tune fixtures also ran without the packs. The four mixer buses produced samples together and the muted master was silent in both rendered layouts. Tests used the Dummy output driver and isolated saves. No speaker, phone, macOS, export or owner enjoyment claim.

## Alpha preparation, 16 December

Integrate the three source changes with the reviewed candidate corrections. Keep the original release and aesthetic refs intact. Replay only the typography edits against the shared intro. Run the release workflow and the ordinary first visit before changing the mix.

For private staging, require a verified import receipt matching the current manifest, exact bank membership, hashes and credits. Default exports must exclude the optional bank and purchased takes. In an explicitly opted-in native Alpha export, use the ordinary player route with the same asset and developer-profile checks. Require the lock on Windows and Linux. Acquire a Web Lock before starting the engine on Web. Block competing tabs before save recovery and verify lock release on return. This is preparation only. Device qualification, owner mix approval, signing and submission are separate.

### Expansion and verification

For each room cue, select from its own takes using the current no-repeat rule. Route the two
story page turns to reading and the five unused fanfares to achievement. Add three bright
jingles and six calm tracks. Check every take in both directions against the manifest before
private staging. Preserve timing, saved settings, progression and developer isolation.

The source integration passed 51 Godot suites, 12 scenarios, Python and workflow. The short
Windows desktop visit earned Humming and reached duet round two. A landscape restart retained
the discovery, equipped the earned scarf and placed the bed. After expansion the sound,
inventory, discovery, relationship, room activity and lock checks passed. Both archive hashes,
172 imported hashes and the ordinary/private preset round trip passed. No device, speaker,
packaged game or enjoyment signoff. The final merged release requires its own full run.
