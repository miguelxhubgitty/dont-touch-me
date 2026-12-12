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
