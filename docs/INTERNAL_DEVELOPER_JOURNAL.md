# Internal Development Journal — Don't Touch Me

## 2026-12-29 · Preparing the first duel update

The previous release checked a companion room, a muted introduction and a different sound bank. Those checks could pass while missing the actual duel. The new release verifies the exported duel scene, both startup markers, loaded native actions and a Web match with a pause-menu mute cycle. Audio import checks use the exact 43 reviewed effects. The browser uses the public fallback. A Windows upgrade trial preserved both files from a populated 0.1.2 installation through two duel restarts.

The first screenshot selection hid most of the character during a jab and a throw. The capture script now selects earlier moments in both movements. The previous captures remain in release history. [Duel implementation](../plans/rivalry.md) · [Release checks](../release/RELEASE_SYSTEM.md).

**Audience:** project owner. Internal, detailed, source-grounded. Not public devlog content.

## Purpose
A living, readable explanation of every important part of the game, from player experience through implementation and release. Record *why* things work as they do, not just *what* changed. Make it possible to question any mechanic, formula, parameter, animation, edge case, test, or release decision with an exact source reference.

## Required sections to maintain
1. **Current snapshot:** version, Git branch and commit, what is live versus locally developed, verified facts and unverified claims.
2. **Player experience:** walkthrough from first launch; click/touch; idle, annoyance, relaxation, sleep, wake; all 15 normal reactions and the special reaction.
3. **Mechanic reference:** variables, defaults, thresholds, timers, random pools, weighting/repetition rules, state changes, interruption rules, recovery, resize/focus behavior, and edge cases. Source function/file references and worked examples.
4. **Animation and rendering:** geometry, transforms, drawing order, timing, hit detection, face/eye attachment, sleeping movement, aspect ratios, performance choices. Explain observations separately from confirmed root causes.
5. **Project anatomy:** Godot version, scene tree, scripts, exported resources, typography, platform configuration and reasons for separation.
6. **Testing:** suites, exact meaning and limitations of checks; smoke tests vs device tests; known defects and regression coverage.
7. **Distribution and operations:** per-format builds, release branching, aesthetic integration, artifact caches, itch.io, website, signing and approvals. Distinguish a draft, upload, live publication and verified availability.
8. **Decision history:** issue, alternatives, chosen solution, rationale, trade-offs, linked commits and what was deliberately deferred.
9. **Open questions and future ideas:** status [idea | planned | in progress | tested | shipped | rejected], priority, acceptance criteria, prerequisites; link to `plans/` and `GAME_ROADMAP.md`.
10. **Change-by-change entries:** date, scope, before/after user experience, technical reason, affected files/functions, tests run, risks, resulting commit, release destination.
11. **Glossary and question index:** explain all technical terms in accessible English and point common questions to exact sections.

## Editorial rules
- Explain in plain English first, technical detail second, examples third; be exhaustive but not repetitive.
- Source facts from the actual code, tests, and Git history. Never invent or infer exact values, implementation choices, or test results. Mark unknowns explicitly.
- Keep **planned** changes distinct from **implemented** and **published** work.
- Record failed attempts and unresolved bugs when relevant; do not quietly erase them.
- Use links to repository files, functions and commits. Do not copy secrets, tokens, private keys or confidential business information.
- Append meaningful dated entries rather than rewriting history; update the current reference sections when behavior actually changes.
- Public devlogs are **separate**. Their brief, dry, critical Butter Boy voice is not required here.

## Development snapshot — November 18, 2026

[CURRENT_STATE.md](../CURRENT_STATE.md) is the current baseline through PR #29. On development main, the Adobe AnimationPlayer renderer and procedural fallback coexist, sleep begins after 18 seconds, and the audio system includes the licensed starter pack, saved master mute and bus levels, and a 0.45-second click streak reset. The frozen Alpha used the historical rules recorded below.

- **Current workflow:** [AGENTS.md](../AGENTS.md) and [BRANCH_WORKFLOW.md](../BRANCH_WORKFLOW.md) define standard review and explicitly authorized sequential batch work. [TESTING.md](../TESTING.md#development-test-runner) provides reusable validation commands.
- **Runner validation:** the authored/procedural fixture now resets accumulated inactivity before each manually started reaction so earlier poses cannot put the next fixture to sleep. The continuous simulation still checks sleep and wake. The full run completed 28 Godot suites and the 19-check disposable Git workflow. Python ran 33 tests with one skipped because the local release package set was unavailable. The frozen Windows ZIP was available for the read-only MSIX staging test. Godot shutdown summaries remain visible in the runner output.

- **Next:** stretch, humming/bobbing, recoil and puffer-huff are the next visual milestone. Design approval and individual verification are pending. The comprehensive architecture review follows it.

## Audited reference — October 31, 2026

This journal is now populated against actual source and Git history. Companion chapters are [the complete implemented pseudocode](ALPHA_BEHAVIOR_SPEC.md) and [the source/evidence audit](ALPHA_SOURCE_AUDIT.md). Together they explain every controller function, all16 reactions, calculations, examples, historical distinctions and evidence limitations. “Internal” means owner-oriented, not private: this repository is public; no confidential information belongs here. Dates use America/New_York.

### Searchable question index

| Owner question / search phrase | Answer location |
| --- | --- |
| Which exact source was published? Is main the same? | [Development snapshot](#development-snapshot--november-18-2026) and [historical snapshot](#current-snapshot-historical-audit) |
| Why does main look different from itch? | [Typography decisions](#typography-and-branch-decisions); pseudocode §11 |
| What happens on the first tap? | [Player walkthrough](#player-walkthrough); pseudocode §2–3 |
| Why does the box ignore me? Can I tap peek eyes? | Pseudocode §2, §7 BOX; [Mechanic reference](#mechanic-reference) |
| Which reactions belong to which tier? Weighted or random? | Pseudocode §3, §7 |
| Can fast tapping guarantee all reactions? | Pseudocode §3: exclusive pools and no discovery guarantee |
| Can I interrupt waking, hiding or running? | Pseudocode §5 and §7 WAKE/BOX/RUN |
| How much annoyance per tap? How fast does it decay? | Pseudocode §3–4 |
| Can it sleep while still annoyed? | Pseudocode §4:100→about14 example |
| Does leaving the app count as idle time? | [Platform behavior](#platform-specific-behavior); pseudocode §4 |
| Why do sleeping eyes jump? Fixed yet? | [Known issues](#known-issues-and-evidence-gaps) |
| Are eyes separate sprites? Why can an interruption snap? | Pseudocode §5, §8–9 |
| How long is every animation? How far does it jump? | Pseudocode §6–7 |
| Does a sign block input? Does flattening prevent taps? | Pseudocode §2, §7 SIGN/FLATTEN |
| Why does running return to center? | Pseudocode §5, §7 RUN |
| How are speech, shadow, props and screen scaling calculated? | Pseudocode §8–11 |
| What was really tested on phones? | [Testing](#testing-and-validation); source audit evidence limits |
| Which builds are public versus prepared? | [Distribution](#distribution-and-release-operations) |
| Where do signing keys, artifacts and notices go? | Distribution section, `.gitignore`, signing guide |
| Has sound, trust, petting or customization been added? | [Future work](#planned-future-behavior) |
| Why were these particular constants chosen? | [Decisions](#recorded-decisions-and-unknown-motivations) |
| How do future approved changes stay documented? | [Change protocol](#ongoing-change-protocol), `AGENTS.md` |

### Current snapshot (historical audit)

| Category | Immutable identity | Meaning |
| --- | --- | --- |
| **Published Alpha runtime** | Export source `9788e0343cb888a31ea9092f7409e2455a961261`; preserved at tag `v0.1.0-alpha` → `d61c86568b40c23a291db7aa2757ffe82e1896e8` |15 regular reactions + WAKE, approved typography, Alpha version metadata. Tag was created at preparation, before publication. |
| **Publication record** | Release commit `6bf3a467bdc994f5a29ebf47975bb10b0c499fc1`, merged at `c2ea4a003403c7568944e74dd069e03a9e9d2bff` | Existing Windows/Web packages made public October31; no runtime change. |
| **Development snapshot** | Latest fetched main `8cee57ced64e5640872518e2a3822a6e93c65d03` | Same controller mechanics, engine fallback font, main project still1.0.0/code1, catalog planning0.1.0-alpha/code2. |

This documentation branch starts directly at that main commit. Runtime paths (`scripts`, `assets`, scene, project and export settings) are identical between9788e03, the Alpha tag and the recorded publication tip. Main differs in typography calls/filtering and release settings/assets, not reaction calculations. “Current” is a pinned audit snapshot, not a guarantee about future moving main.

Recorded live destination: [wandiel.itch.io/dont-touch-me](https://wandiel.itch.io/dont-touch-me), No payments, In development, Public Alpha, browser play and Windows download. This task reads Git publication evidence; it does not freshly certify server state or download/inspect binaries. Main's older distribution tables and preparation reports retain earlier unpublished snapshots. Use the later release-branch publication record for historical publication status, not an old all-unpublished table.

### Player walkthrough

Launch shows a warm portrait canvas, title, two small captions, black blob, white eyes and faint shadow. It breathes, wobbles, blinks and looks around. No menu, tutorial modal, score, level, win/lose condition, persistent progress or sound exists.

A left click/finger press on its **current visible shape** adds7–10 hidden annoyance. First hit chooses blink, side-eye or squish, dismisses the introductory text and flashes short touch marks. Background presses do nothing. Quick successive hits escalate through complaints, evasive motion, defensive gestures, hiding and running. Selection is uniform among the current tier except the last started reaction; older tiers aren't retained. Rapid escalation can skip seeing earlier reactions.

After2.5 simulation seconds without an accepted hit, annoyance decays4 points/second. At24 seconds idle, once any reaction has finished, it sleeps with slow breathing, thin eyes and rising z/Z. Sleep doesn't require zero annoyance. A successful body hit adds annoyance, wakes and starts “I was DREAMING.”; another hit can interrupt WAKE. Restart resets all memory. Losing focus freezes automatic time, so unfocused real-world time doesn't advance sleep. See pseudocode §1–7 for exact ordering and exception cases.

### Game architecture and scene organization

| File/resource | Responsibility | Alpha versus main |
| --- | --- | --- |
| `project.godot` | Entry, version,720×1280 canvas,432×768 preview, portrait, input emulation disabled, Compatibility renderer/background/icon | Alpha0.1.0-alpha; main1.0.0; common layout/input |
| `main.tscn` | One root `Node2D` named DontTouchMe with blob script | Identical |
| `scripts/blob.gd` | Entire input, hit detection, annoyance, timers, reaction state, pose and drawing | Common mechanics; font/filter differences |
| `scripts/typography.gd` | Measures/draws cached phrases or fonts | Alpha only |
| `assets/fonts/`, `assets/typography/` | Space Grotesk/OFL/title variation, ten whole-phrase images/metrics | Alpha only; no Ink Free font distributed |
| `icon.svg`, `assets/icon_*` | Launcher resources | No gameplay logic |
| `export_presets.cfg` | Exports, excludes/notices, version/build settings | Main3 presets; Alpha6 including Web/Linux/macOS |
| `tests/` | Behavior/layout/fingerprint, optional rendering, packaging fixtures | Alpha additionally typography; later release additionally itch tests |
| `release/tools/` | Authoring, validation, integration, packaging, reports | Operator tools, not game runtime |
| `release/catalog/`, `release/distribution/` | Shared metadata, platform prerequisites and publication records | Some main records predate published release records |
| `release/assets/` | Historical store captures with fingerprints | Not used to animate the character |
| `plans/`, `GAME_ROADMAP.md` | Proposals | No runtime effect |
| `docs/` | Public support/privacy and owner-oriented implementation docs | Not confidential storage |
| ignored `builds/`, `test-output/`, `.godot/` | Local outputs, QA and caches | Not source-controlled; may be absent on another machine |

There are no child eye nodes, physics bodies, collision nodes, animation players, tweens, plugins, backend, HTTP requests, accounts, analytics, ads, purchases, currency, audio players or save storage in the controller. Bundled resource loading isn't content downloading. Web hosting still involves an external host; native offline gameplay doesn't imply the host collects no connection data.

### Mechanic reference

Pseudocode §1 lists **every** variable/default, §2 input/hit order, §3 exact pools/boundaries, §4 update order/timers, §5 interruptions and movement, §6 base pose/math and §7 all16 reaction branches. This companion specification is the detailed mechanic chapter of this journal, including worked examples and test references per system.

There are three layers of state. Session behavior consists of annoyance, idle time, sleep, last-started reaction, clock and random generator. Active reaction consists of one enum value, elapsed time and movement origin/destination/direction. Derived drawing pose consists of position/scale/angle, eye opening/gaze, prop amounts and speech. `_update_pose` resets the drawing pose to breathing defaults, then applies exactly one reaction's formulas.

This prevents competing animations from accumulating corrupted scales or positions. It doesn't blend interrupted poses: a jump interrupted by another hit can snap to anchor.y; shake displacement can become the next resting x. RUN/BOX protection is in `touch_at`, not in `begin_reaction`; tests directly calling the helper can bypass that protection. Resize clears reaction/recenters even during escape, retaining annoyance, sleep, timers and last reaction. Wake takes precedence over ordinary selection; annoyance increment happens first.

Annoyance isn't a permanent idle facial expression. It selects a pool when input arrives; reaction pose supplies expression. It decays during long reactions too. All blinks/gaze timers continue while asleep/reacting, even if visually overridden. Natural idle blinking doesn't count as a reaction or change repetition history. The last started reaction includes interrupted ones and WAKE, not merely completed animations.

Hit shape is the current transformed80-point outline. Peek eyes accept before cardboard/flaps reject; other exposed body then accepts. Sign/hand/speech/shadow/z marks have no independent hit shapes. Turning and flattening alter the visible polygon but never grant total immunity. Pseudocode §2 documents rectangular cardboard versus rounded drawing and edge/pixel limitations.

### Animation and rendering

| Animation group | Complete contents / detailed reference |
| --- | --- |
| Idle | Awake/sleep breathing, wobbling outline, discrete random gaze,0.17-second natural blink; pseudocode §4/§9 |
| Calm | Surprise blink/stretch, directed side-eye/tilt, damped squash; §7 reactions1–3 |
| Annoyed | Narrow eyes/angular oscillation, Don't tilt, Seriously asymmetric eyes/upward gaze, eased slide; reactions4–7 |
| Angry |175-unit hop,11 horizontal/9 angular shake cycles, pancake, eye-fade turn/rear arc, swelling STOP/jitter, raised NO sign; reactions8–13 |
| Furious | Shared shout/sign, cardboard rising/peek eyes, offscreen exit/wait/peek/return with hopping; reactions12–15 |
| Wake |100-unit startle, oversized eyes then abrupt squint, complaint; reaction16 |
| Secondary | Shrinking jump shadow, fading touch ticks, introduction fade, speech hold/fade/vertical offset, rising/fading sleep letters; §8–10 |

Normal eyes share body rotation/scale, with local centers shifted by gaze. The locally wobbling outline doesn't deform the eye-center coordinates. Props, box eyes, speech and sleep letters are drawn after restoring the identity transform, so don't inherit body squash/tilt. Eyes have minimum vertical radius2 even asleep. Alpha handwritten **text** uses images, but the character itself remains procedural.

“Smooth animation” needs precision: easing/sine formulas are continuous inside phases; gaze updates, state switches, interruptions, RUN's phase scale change and WAKE's eye switch are discrete. Existing tests verify valid/completing poses, not universal visual continuity. There is no sprite rig, skeletal constraint solver, physics jump, velocity/friction system, custom safe-area solution or separate dynamic layout engine. Fixed logical margins and reference scaling are described exactly in pseudocode §9.

### Typography and branch decisions

`c0bfa4e` installed approved actual-game typography: Space Grotesk, title weight600, cached complete Ink Free phrases. Runtime lookup is exact-string based, with stored advance/ascent and size/160 scaling; unknown strings fall back to Space Grotesk. Ten phrases include one marketing-only phrase, not an extra reaction. No installed Windows font is needed during play, and no proprietary Ink Free font file/per-glyph atlas is shipped. This is a source-confirmed implementation choice, not a comprehensive legal opinion about all artwork rights.

`c739782` restored fallback-font gameplay development on main while retaining aesthetic history. Because the old font commit is already an ancestor, normal merging doesn't reapply reverted presentation. The release helper applies a reviewed three-way patch using fixed base `5be3a20`, not moving main; otherwise later gameplay could enter the inverse patch. A temporary Git index detects conflicts before touching real files. Tests simulate later gameplay/version edits and overlapping font edits.

New releases start from current main, integrate only approved presentation, validate, freeze words/gameplay and explicitly finalize artwork once. Reuse cached phrases unless wording/treatment changes. Do not replace the whole script from an old aesthetic tree or merge a finished release wholesale into main. This documentation task ran no generators and touched no approved artwork.

### Platform-specific behavior

**Windows:** native mouse path shares touchscreen logic. Preview432×768/reference720×1280. Alpha unsigned x86_64 output embeds project data. Recorded120-frame exported-executable headless smoke detects startup/runtime failure, not complete graphical compatibility. Public Windows download verification compared unpacked file bytes because itch can reconstruct ZIP containers.

**Android:** native pressed screen touch, duplicate emulation off, portrait ARM64. Alpha0.1.0-alpha/code2 differs from old1.0/code1 reports. Debug APK is testing only; release-mode AAB is unsigned and needs authorized signing. Recorded minSDK24/target36/alignment belong to the specified artifact. No runtime network permission. No separate Android gameplay implementation or per-finger lock.

**Web:** Alpha adds single-thread export, canvas resize policy2 and initial canvas focus, no PWA. Release handoff requires HTTP(S), WebAssembly and WebGL2. Godot4.7 startup handling is browser test tooling, not gameplay. Recorded desktop/mobile-sized browser checks use desktop Chromium/software WebGL, not a physical mobile browser. Host/browser focus/fullscreen/resize behavior isn't exhaustively certified by the shared application-focus handler.

**Linux/macOS:** cross-export structure/package checks exist; native runtime unverified on the Windows host. macOS Universal is unsigned/not notarized. No native-compatibility claim follows from source visibility or a structurally valid ZIP.

**iOS:** intended shared GDScript/portrait implementation, but no actual Team ID/provisioning/archive/device validation in Alpha. Windows template files aren't Xcode/SDKs. The older `release/IOS_EXPORT.md` has1.0 examples: use the versioned release catalog, not those old values, for an Alpha operation. Native Mac/Xcode/signing and validation remain prerequisites.

**Shared resize/focus:** changed logical size cancels reaction and recenters without resetting annoyance/sleep/history. Focus loss stops automatic processing, not direct helper calls or an explicit input flag. No wall-clock catch-up/save-resume/safe-area query. Four ordinary logical layouts are numerically covered; arbitrary tiny, landscape and notched displays aren't certified.

### Testing and validation

These are **historical results**, not reruns made to write this document. Test source was inspected to distinguish assertions from claims.

| Evidence | Recorded result | What it means / limitations |
| --- | --- | --- |
| Alpha `behavior.gd` |320,270 checks passed | Tier boundaries/250 sampled selections per boundary,16 lifecycles, polygon vertices/bounds, box eyes/shield, spam/protected escape,1000 hits, sleep/wake/input/resize. Many checks repeat vertex assertions, not320,270 unique scenarios. |
| Alpha `release.gd` |237,076 passed | Four actual logical SubViewport sizes, dispatched input,41 pose samples/reaction, direct16×16 helper transitions, focus flags, thresholds,3×6000-frame seeded sessions. Not device evidence. |
| `fingerprints.gd` |17 passed | LF/CRLF equivalence, real source/binary changes/missing/unknown modes rejected. Hashes identify content, not visual quality. |
| Alpha `typography.gd` |127 passed | Font/weight, phrase coverage, transparency/metrics/width, title fit, no Ink Free font file. Absent intentionally on main. |
| Alpha package |205 passed | Metadata limits, captured-source fingerprints, images/formats, exclusions/notices/configuration. Earlier main179/aesthetic196 are different snapshots. |
| Python distribution |14 tests passed | Free-policy/catalog/path/version, export tampering/reuse, notices, executable ZIP bits, stale validation and unavailable outputs. Fixture checks, not fresh exports. |
| Branch workflow |19 assertions passed | Isolated local clone: clean-branch guards, preservation of later gameplay/version, conflict preflight, no capture replacement. |
| Render suite |18 states +4 aspects historically | Contact sheets sample one pose/reaction plus idle/sleep, not full motion videos. |
| Alpha Windows/Web |120-frame Windows smoke; browser432×768 and390×844 startup/click/touch/resize, no recorded runtime errors | Desktop automated export/browser evidence, not physical phone performance. |
| Earlier Android9 BlueStacks |Then-existing1.0 APK at900×1600 and720×1280 portrait profiles | Pre-Alpha evidence; no claim Alpha APK was device-tested. No newer Android/16 KB runtime/physical/iOS evidence. |
| Publication |Public hosted startup + Windows download content match | Recorded availability then, not exhaustive compatibility or current hosting recertification. |

Retained historical failures/corrections: stale sleeping state initially contaminated an escape-spam test; isolating `asleep`/`idle_time` resolved setup. Windows newline differences caused false capture hashes; text-only normalization preserved actual-change detection. Three-way `--check` could predict conflict without failing; temporary index fixed preflight. Android Gradle shutdown/daemon issues were recorded as tooling evidence; warnings weren't called device testing. Initial itch push failed on email verification; subsequent owner verification permitted uploads.

For future implementation run the normal import/behavior/release/fingerprint checks in `BRANCH_WORKFLOW.md`, check exits and script error output, add visual/device evidence when required. Rendering is optional for pose/layout investigation; marketing generators run only at freeze. Jitter work needs uninterrupted multi-cycle visual evidence because current suites don't measure temporal eye smoothness. This documentation pass's own static verification is in the source audit.

### Distribution and release operations

Editable source of release information is `release/catalog/game.json`: Alpha0.1.0-alpha, native0.1.0, Windows0.1.0.0, Android code2, stable application ID `com.littlebutterflyproductions.donttouchme`, WANDIEL brand and recorded legal publisher. Owner still confirms rights, audience, account status and actual declarations. Listing views are generated, not independent metadata authorities. Main may hold a catalog referring to aesthetic resources not installed yet. Don't run sync on this documentation branch: it changes project/export settings and is release-only.

`release/tools/release.py` validates catalog, synchronizes metadata, checks tools, validates engine/source/captures, finalizes assets, exports clean source, packages/reuses formats and writes manifests/checksums/reports. Cache keys include runtime/config/engine/template fingerprints and byte-verified output. Shared metadata/notices can need repackaging without engine export. A file alone isn't a successful export; exits/logged runtime errors remain failures. Outputs/receipts live ignored under `builds/v<version>/` and aren't guaranteed present on every checkout.

Prepared formats are Windows, Web, debug Android APK, unsigned AAB, Linux and macOS; iOS explicitly unavailable. Platform checklists reuse compatible artifacts. A25-platform registry means preparation records, not25 live publications. Portal integrations, production signing/review and native testing remain separate. F-Droid is blocked by the original code/art lacking a FOSS license; public code visibility isn't a license grant.

Only Windows and HTML5 are recorded public on itch, project5273390; windows/html5 upload IDs20184231/20184236 and completed builds2263119/2263122. Existing bytes were reused. Old “prepared, not published” reports describe their original time. Butler status doesn't prove visibility; hidden upload flags don't hide an existing public page. Draft uploads required actual-page confirmation, and the later adapter refuses pushes to the recorded published listing. Future updates need their own version/validation/publication authority. Public devlogs similarly require approval.

Pages support/privacy were published from main `/docs` earlier. The later publication record explicitly notes hosted policy still says1.0/October29 and lacks Alpha web-host context; itch disclosed this and linked host privacy. Don't claim that hosted policy was updated here. Separate website deployment is outside this game task; source pushes aren't authorization for DNS/accounts/payments/submission.

Signing remains owner-controlled outside Git. `.gitignore` excludes builds/imports/export credentials, key formats/profiles and APK/AAB/IPA/PCK. Debug signing isn't production identity. `release/PRODUCTION_SIGNING.md` describes key generation, separate password storage, independent encrypted backups and verification; no production key was created here. Aesthetic builds include engine notices and Space Grotesk OFL. Engine notices do not license the original game.

### Recorded decisions and unknown motivations

| Decision | Verifiable reason/evidence | Trade-off or unknown |
| --- | --- | --- |
| Single clock/derived pose | blob top comment explicitly avoids asynchronous reactions/overlapping tweens | Prevents conflicts; doesn't blend interruptions. No archived tween prototype comparison. |
| BOX/RUN protection | touch handler comment says escapes must finish under frantic tapping | Hits can still add annoyance/flash; no restart. |
| Shared silhouette/flaps | `46eeff3` adds shielding/peek-eye checks and shared flap polygons | Not antialiased-pixel-perfect. |
| Procedural minimalist character | Initial implementation meets small comedy/asset constraints | Per-draw polygons/styles allocated; no ordinary-phone profiling record. |
| Whole-phrase handwriting | `c0bfa4e`, runtime/authoring comments: complete images, no proprietary font shipped | New dialogue needs coverage/finalization; runtime fallback remains. |
| Basic main/styled release | `c739782`, workflow instructions separate quick gameplay iteration from artwork generation | Development preview differs from public presentation. |
| Fixed integration base/temp index | workflow report and paired fixes preserve future edits/reject overlap | Conflict requires review, not whole-file replacement. |
| Portable text hashes | inventory/source-fingerprint changes normalize only equivalent newlines | Actual content/binary changes still fail; historical manifests retained. |
| Separate Alpha/engine versions | `9788e03` sets game0.1.0-alpha, engine remains4.7.2 | Old1.0 docs aren't Alpha release settings. |
| Free/no payments | Catalog/tests/publication record enforce this release policy | Future cosmetics are an idea, not implemented monetization. |
| Exact tuning constants | Source proves every value, including7–10,24 seconds and155 movement | No preserved experiment/rationale explains each choice. Don't invent playtest psychology or rejected alternatives. |

### Change-by-change history and milestones

**2026-10-29 — first playable (`9307c4b`).** One scene/controller implements15 reactions plus wake, hidden annoyance, procedural body/props, input, idle breathing/blinks, portrait layout and exports. No earlier in-repository prototype exists to compare. The single-clock architecture is already present; motivations beyond source comments and committed goals aren't recoverable.

**2026-10-29 — Android/import and correctness (`ca4c5d8`, `46eeff3`).** Enabled Android texture imports. Covered cardboard previously counted as body: added shielding and clickable visible peek eyes. Shared `_box_flaps` between hit/render geometry; themed launcher uses blob art. Broader validation retained exactly16 reactions. Source diff verifies actual before/after, not just commit title.

**2026-10-29 — package/policy/audit (`ecdb9bb`, `b301c9e`, `a6bacc4`, `58523bb`).** Built release graphics/listings/privacy/rating drafts/notices/checklists/signing guidance. Published Pages, reinspected old1.0 Android packages, recorded two-profile Android9 emulator pass and no physical/iOS claims. Fixed portable inventory hashing; concurrent distribution/business docs merged normally. `f902ddf` later removed public business README. Historical reports aren't rewritten into Alpha results.

**2026-10-30/31 — presentation and integration (`c0bfa4e`…`7ea86fc`).** Approved actual-runtime fonts/phrase images, then basic main restoration `c739782`. `5be3a20` establishes fixed integration base. Main/aesthetic paired tooling fixes add portable validation and temporary-index preflight; overlap regression cases preserve newer gameplay/version. `WORKFLOW_VALIDATION.md` records19 assertions and suites on basic/aesthetic/integrated fixtures. No new mechanics.

**2026-10-31 — Alpha preparation (`a35fb02`, `9788e03`, `d61c865`).** Fresh release from main `7ea86fc`; approved typography applied at `a35fb02`, Alpha version/art frozen at `9788e03`, which is actual export source. Multi-format pipeline added by related release/main commits `78356d9`/`6842e56`; Web/Gradle startup fixes `4713bc1`/`a250b99`; engine/error-evidence fixes `ede5a6c`/`df018a8`. Paired hashes reflect changes on distinct ancestry, not separate game versions. `d61c865` records local artifacts and milestone tag, explicitly before publication. iOS unavailable.

**2026-10-31 — draft uploads and Windows platform correction.** `b8c04e9` adds Butler guards. First push blocked by account email; after owner verification `2d0e3b6` records both completed private channels. `ee0372c` integrates related tooling on main. `0815422` fixes Windows checkbox without duplicate upload; `abfe1eb` records it on main. Private hosted browser startup observed. No Linux/mac upload without native validation.

**2026-10-31 — proposals only (`b9fa56f`, `d79c3b4`, `ed70cc4`, `2c5a708`).** Future audio/expansion roadmap, reported sleep-eye jitter, explicit separation of plans from implementation, preferred hidden-sleep-eye proposal. No sound or hidden sleep eyes implemented. Investigation/visual acceptance still pending.

**2026-10-31 — public release (`6bf3a46`, merge `c2ea4a0`).** Owner authorized public itch visibility. Existing HTML5/Windows packages reused. Public page/browser startup/download checked; downloaded Windows file contents matched original package, while reconstructed ZIP container wasn't assumed byte-identical. Older hosted policy label remained explicitly outstanding. These records live on the release branch, not audited main.

**2026-10-31 — documentation gate (`9c5becb`, `1741ec2`, `8cee57c`).** Journal scaffold/standard, separate Butter Boy public voice, explicit owner-approved pseudocode before meaningful behavior changes. Scaffold was not evidence of comprehensive documentation until populated here. Existing Alpha behavior isn't retroactively a feature proposal.

**2026-10-31 — this documentation branch.** Created complete behavior reference/source audit, populated this journal and clarified required AGENTS sequence. Read pinned Alpha, current main, plans and history; document all controller branches, tests, baseline differences and gaps. Static verification results live in source audit. No gameplay/audio/graphics/configuration/binaries/tags/publication changed. Find resulting commit with `git log -- docs/ALPHA_BEHAVIOR_SPEC.md`; it is a review PR, not a merge/release.

### Known issues and evidence gaps

Only focused plan under `plans/` is [sleep-eye-jitter.md](../plans/sleep-eye-jitter.md): owner observed small eye jumps during sleep/breathing. Preferred proposal hides fully sleeping eyes and restores on wake, keeping body breathing; smooth anchoring is an alternative. Investigation also refers to preserving expression/placement. Resolve those precise choices in owner-approved pseudocode before implementation rather than silently treating conflicting prose as permission. Root cause is unverified. Continuing discrete idle gaze is a source fact, not proof it causes the reported artifact.

Other limits in pseudocode §12: interruption snaps, RUN phase pose switches, tiny-width clamp intervals, no safe-area handling, direct helpers trusting callers, no guaranteed discovery, focus handler changing processing only. These are source-derived limitations/unsupported cases, not all reproduced crashes. No game bug was fixed here.

Missing evidence: why each tuning number was selected, earlier unpublished prototypes, temporal eye-smoothness assertions, Alpha physical/newer-Android/iOS/native-Linux/native-macOS certification, current server/account/legal status. Export/tag identity is corroborated by Git runtime-tree equality and recorded provenance; no new binary/server download or reverse engineering was done in this task. Stronger binary provenance would require separately scoped artifact/PCK verification.

### Planned future behavior

| Item | Status | Priority, dependencies and acceptance |
| --- | --- | --- |
| Sleep-eye stability | Planned, not implemented | Next gameplay patch per plan: reproduce cycles/root cause, approve hide/restore or anchoring pseudocode, visual multi-cycle and regression evidence. |
| Audio personality | Idea/design roadmap; no clips/code | Choose quiet/ambient/music/vocal direction, event-to-sound map, original/licensed clips, buses/mute/focus/browser behavior, then approve. |
| More idle/reactions | Idea | No approved count/timing/target version; preserve16 until approved. |
| Counters/statistics | Idea | No tracking/display/save implementation; design persistence/privacy/UI first. |
| Outfits/furniture/customization | Idea | No inventory/unlock system; art/scope/performance unapproved. |
| Trust/petting from respectful approach | Idea | No trust variable/threshold, slow-motion/hover gesture or progression exists. |
| Cosmetic monetization | Possible idea | Current pipeline free/no payments; store design and new authorization required. |
| Native iOS/broader Android validation | Release prerequisite, incomplete | Tools/signing and actual device evidence, not an implemented mechanic. |
| Hosted policy Alpha/hosting label | Outstanding documentation follow-up | Recorded at publication; not changed under this source-documentation scope. |

Sources: [GAME_ROADMAP.md](../GAME_ROADMAP.md), sleep plan, immutable publication report and release handoff. No invented schedules, approvals or implementation progress.

### Ongoing change protocol

**Proposal → Pseudocode → Owner approval → Implementation → Testing → Journal update → Release preparation.** Proposal records current behavior/problem, intended behavior, edge cases/acceptance and target version. Pseudocode states branches/calculations before code. Explicit owner approval applies to that design, not all future gameplay. Material implementation deviation returns to approval.

Validate implementation against approved specification. Update plan status, English/pseudocode/diagrams, affected function/commit references, tests/limitations and this journal together. Preserve immutable Alpha reference when writing a later version. Prepare a new release through the basic-main/aesthetic/finalization/export gates; never silently rebuild/retag Alpha. Each journal entry records date, player-visible before/after, source, actual rationale/alternatives, approval evidence, validation, commit and release destination. Public devlogs remain separate approved publications.

### Glossary

| Term | Ordinary meaning |
| --- | --- |
| Alpha | Early public playable version, not certification for every device/store. |
| GDScript | Godot language containing game instructions. |
| Scene/node/Node2D | Saved arrangement of game objects; a two-dimensional drawable object. |
| Function/variable/constant | Named instructions; stored changeable value; intended fixed value. |
| Enum/state | Numbered named options; current condition/behavior. |
| Vector/logical canvas | x/y pair; coordinate space mapped to physical screen pixels. |
| Transform/local/world | Position+rotation+scale mapping; relative-to-body versus overall-canvas coordinates. |
| Polygon/silhouette/hit test | Joined points forming shape; body outline; checking allowed input area. |
| Occlusion | Cardboard covers body and blocks its touch area here. |
| Delta/clock/normalized time | Update seconds; accumulated simulation time; progress0…1. |
| Envelope/ease/lerp | Rise/fall multiplier; smoothed progress; numeric blend between positions. |
| Radians/PI/TAU | Angle units; half turn≈3.14159; full turn≈6.28318. |
| Opacity/alpha/antialiasing | Visibility0…1; transparency component; smoothing pixel edges. |
| Raster/mipmap | Pixel image; smaller texture versions for scaled display. |
| Font advance/baseline | Text layout width; reference line positioning letters. |
| Seed/random pool | Start value making test random sequence repeatable; eligible choices. |
| Clamp/threshold | Keep number in limits; boundary deciding a branch. |
| Tween/crossfade | Automatic interpolation object; blend old/new poses. This controller uses neither. |
| Headless/smoke/regression | Without a display; brief startup check; repeatable established-behavior check. |
| Viewport/SubViewport | Drawing/input area; separate area used for logical-layout tests. |
| Commit/branch/tag/PR | Saved snapshot; moving development line; named milestone; review request. |
| Three-way merge/temporary index | Combine using shared history; isolated staging area for preflight conflicts. |
| Fingerprint/SHA-256/LF/CRLF | Content identifier; hash method; Unix/Windows newlines. Text normalizes equivalent endings; images don't. |
| Export/package/artifact/manifest | Platform output conversion; arrange distributable files; result; recorded checksums/metadata. |
| APK/AAB/PCK | Android install package; Play input bundle; Godot packed resources. |
| Signing/provisioning/notarization | Cryptographic identity; Apple team/device authorization; macOS distribution verification. |
| Draft/uploaded/published/verified | Private prep; remote bytes accepted; public availability; evidence for a stated claim/time. Separate milestones. |

Glossary descriptions grant no approval, original-game license, store guarantee or physical-device testing claim.

## November 3, 2026 — M1 placeholder audio playback structure (approved, local development)

Owner explicitly approved plans/audio-playback-placeholder.md before implementation. Located the unchanged existing alligator study in audio/prototypes, SHA-256 21e128bb80c68eb261468b2f9400335bfbeaad982da8505fead02fde623ec270. Read the opportunity evaluation at b261c0b on origin/docs/audio-sfx-opportunity-evaluation-2026-11-03 directly; did not merge/cherry-pick foundation, aesthetics, release or MSIX work. Existing dirty files preserved.

Previously the controller was silent. It now creates a dedicated scripts/audio_manager.gd child from Blob._ready, using audio/blob_events.json to independently name every contact/voice/action opportunity. All assigned events reference the exact same CC BY-NC 3.0 MattesHaus alligator WAV as an owner-authorized temporary development placeholder; no new sounds, edits, source recordings or production audio approval. Full attribution remains in audio/prototypes/M1.3R_ALLIGATOR_NONCOMMERCIAL_SOURCE.md. No packaging/publication took place.

The flow is: accepted body hit -> existing reaction selection/protection -> reaction-specific contact ID; begin_reaction -> cancel old clips/pending cues -> establish new audio act; advance -> compare normalized animation phase -> consume each eligible cue once -> preserve original gameplay completion and sleep order. Landing is processed before JUMP state clears; WAKE uses its existing half-arc/eye-change markers. Sign/box rise, hold and release derive from the actual envelope; slide stops at its destination phase; RUN quiets at offscreen hold. Optional entries are defined but disabled. Natural idle/blinks/gaze, missed/background/cardboard hits, bubble UI, launch/resume and resize remain silent.

AudioManager.play_event limits playback to one contact, one voice and one action player; 100ms contact and 300ms vocal spacing; suppressed cues never queue. tick follows game simulation time and caps snippets at 0.30s contact/action and 0.45s voice, with a final 25ms fade. Interruptions stop immediately, protected BOX/RUN contacts do not restart performances, and focus/mute/tree pause stop sound. muted is a property/API; no settings UI, extra visual or future user-SFX category was added. Read-only trace is opt-in and bounded to 512 names. No audio path uses gameplay RNG or modifies reaction tuning/pose math. Replacement of an event stream/level/cap/enabled state is done solely in JSON; no gameplay-code rewrite.

Validation in Godot 4.7.2: tests/audio.gd passed 36,658 checks, covering all 16 reactions, optional-event enablement in tests, marker boundaries/no repeats, interrupted/resize landing suppression, protected contacts/cardboard silence, cooldowns/caps, sleep/wake, mute/focus/pause and skipped-frame suppression. Compared 3,600 seeded frames against an exact locally saved pre-change blob.gd: hit results, annoyance, timers, reactions, sleep, position/scale, eyes/gaze and RNG state match. This snapshot is ignored/local and future tests explicitly skip that comparison when absent. Existing behavior suite passed 320,270 checks; release suite passed 237,076. Actual WASAPI mixer probe captured 8,704 nonzero frames (peak 0.048226), then 7,680 muted frames (peak zero); no new audio file saved. Audio suite with mixer cleanup drain exits cleanly. Total assertions across these three suites: 594,004, zero failures.

Limits: initial editor import saw sandbox user-directory warnings, resolved for test runtime with workspace APPDATA/absolute logs. Dummy-driver rapid simulation and legacy immediate-quit release tests report pending playback/resource cleanup (8 objects in last WASAPI release run); their assertions pass. The new audio test allows mixer drain and exits cleanly. No subjective listening approval, rendered frame-by-frame sync review, browser/mobile audio validation or new release claim. audio/README.md records every event/marker, enabled choices, stream replacement, attribution, mute API and exact results. No gameplay redesign, approved typography/artwork changes, MSIX work, branch merges, commits, pushes, devlogs or publications.

### Dedicated review branch

Owner authorized isolating this implementation onto feature/audio-playback-placeholder and opening a draft PR against main. Only the audio implementation, central map, alligator placeholder/import metadata/attribution, tests, plan and this audio-specific journal section were copied. Unrelated local visual/distribution/release changes and other prototypes remain in the original checkout. No foundation/aesthetic/release/MSIX branch merge and no game release publication. Clean-checkout validation results are recorded in audio/README.md and the draft PR.

## Audio mute toggle — November 4, 2026

The owner approved the proposal on feature/audio-mute-toggle. The main scene now has a small Sound Off / Sound On button. After BlobAudio is created, the button loads the boolean preference from user://audio_settings.cfg, defaults to muted and applies the preference through the existing manager. Native touch is consumed by the button. Releasing outside cancels, and changing the setting never enters the blob poke handler. The existing mute setter stops playback immediately and consumed cues stay consumed. A failed save keeps the current session choice.

Godot 4.7.2 mute tests passed with zero failures, including viewport mouse and touch input, startup fallback, persistence, failed save, stopping active sound and no replay. The audio, behavior and release suites passed 557,727 assertions. The behavior suite emitted a playback cleanup warning at exit. The button was visually checked at 432×768 and 960×540. Touch was tested through Godot viewport events. Separate owner merge approval remains required.

## Public Alpha historical MSIX gate

On the owner-approved PR #6 tooling branch, historical packaging now reads the pinned PR #11 release manifest and resolves the version and approved icon from the immutable Alpha tag. The exact ZIP and executable hashes prevent development audio from being packaged under the Alpha version. The normal build-receipt path rejects this version. The adapter validates the output archive's identity, staged payload and logos before retaining an MSIX. Ten MSIX and nineteen distribution tests passed on Windows, including staging the original ZIP. Real packaging and install checks await the SDK and exact Partner Center identity.

## November 11, 2026 — Scoped Adobe runtime integration

The integration branch started at protected main `65dcc5c`. Runtime commit `0ee1dad` activates the native renderer from the normal scene. The controller still chooses and interrupts reactions, schedules audio and handles input. The renderer owns the approved idle and 16 clips, follows the controller's position, and uses the displayed outline for authored hits. Sleep retains the procedural drawing and hit test. JUMP is enabled by the scene independently of renderer choice. It travels 230 px over .85 s with a 175 px apex, recovers for .20 s, and returns from an offscreen landing. Both paths use the shared bubble renderer so layout and typography use the same measurements.

The prior JUMP audio failure was reproduced by sending a focus-out notification with the sample loaded and mute off. The audio manager correctly suppresses playback while unfocused. The synchronous test now controls focus, verifies a single .85 s cue, exercises a frame crossing both contact and completion, and verifies that a cue skipped while unfocused is never replayed. There are no production audio changes.

The reviewed typography branch changed controller text helpers that the experiment moved to support foreground canvases. The release helper now applies a controller-specific three-way patch when the Adobe adapter is present, while continuing to source the approved type assets and other changes from the pinned historical base. The temporary index still rejects overlapping edits before staging. The disposable fixture passed 19 workflow checks, 127 typography checks and 135 pixel-exact bubble cases. The basic-font scene remains the development default.

Godot 4.7.2 passed all 22 applicable suites after two test fixtures were corrected. The idle test had a stale comparison report after removal of the PNG reference. The rendered-body fixture now freezes its actor's automatic processing and hides the foreground layers during contour checks. The independent hit suite passed 4,960,952 checks. Rendered validation covered 198 cases and 2,620,492 probes with a maximum gap of 0.482207 px. The normal scene completed all reactions in both renderer modes. Python reported 31 passed and two skipped. A disposable 34-entry Windows resource ZIP ran for 120 frames and contained no experiment media or tools. Physical touch, web and device performance remain unverified. The existing noncommercial placeholder sample is still in the development pack and requires release review before any audio-enabled distribution.

## Stretch idle — implementation review

The [approved Stretch plan](../plans/stretch-idle.md) adds an occasional silent stretch at existing idle-clock time. Native breathing and the procedural pose share the stretch envelope and preserve their respective moving hit outlines. The reserved Humming selection still shows normal breathing in this branch. The focused fixture exercises both rendering paths, interruption and sleep.

The [Stretch refinement](../plans/stretch-refinement.md) exaggerates the grounded silhouette and closes both eyes completely at the hold. Both renderers still use their transformed outlines for pokes.

## Humming idle — implementation review

[Humming](../plans/humming-idle.md) now uses the reserved idle choice. Both renderers sample three silent bobs from the shared inactivity clock and keep the existing sleep and poke rules.

The [Humming refinement](../plans/humming-refinement.md) morphs the white ovals into shallow arches over the three existing bobs. A short blend restores the ordinary eye shape after an interruption.

## Recoil reaction — implementation review

[Recoil](../plans/recoil-reaction.md) enters the lowest annoyance tier. Near a boundary the horizontal movement is reduced while the hop and startled eyes remain. The body returns to its starting anchor. Authored scale tracks and procedural poses use the existing reaction clock.

## Puffer-huff reaction — implementation review

[Puffer-huff](../plans/puffer-huff-reaction.md) adds a short defensive inflation to the second tier. Its authored and fallback outlines anchor the same visual-only spike treatment. The existing transformed body determines touch acceptance.

The [Puffer-huff refinement](../plans/puffer-refinement.md) adds a 0.18-second contraction and 0.09-second inflation. The inflated body holds until 0.90 seconds and recovers by 1.35 seconds. The spikes follow that motion and stay outside the hit contour.

## Animation audio cues

The [approved audio plan](../plans/animation-audio-cues.md) adds four original synthesized WAVs. Stretch and Humming ask for the existing voice slot at actual idle activation. A busy slot leaves the new idle silent. Other idle exits fade only audio owned by that idle. Recoil and Puffer-huff use the existing reaction start dispatcher and click attenuation. The Puffer-huff recording starts with the contraction and places the air burst at 0.270 seconds. Its import preserves the approved PCM timing. The dedicated suite runs through both renderers and covers suppression, ownership, cooldown, routing and interruptions.

## Annoyance Stage 1 — November 19, 2026

The [approved Stage 1 plan](../plans/annoyance-stage-1.md) gates annoyance gain on successful pokes. In `scripts/blob.gd`, `touch_at()` uses the controller clock and the existing time since the last accepted poke. It starts a fresh streak when either reaches 1.8 seconds from its respective poke. The first four pokes earn the full 1.8–3.6 point roll, then gains fall to 80%, 60%, 40%, 20%, and zero. The ninth and subsequent pokes still follow the established reaction rules. BOX and RUN retain their protection against restarts.

The rejected-input branch in `_handle_player_touch()` subtracts 1.8–3.6 points for cardboard and 0.9–1.8 for a miss. Those events leave the successful-poke streak and inactivity clock alone. Genuine misses retain their user audio; cardboard stays silent. The audio streak still uses its own 0.45-second interval. The existing tier cutoffs, sleep threshold, and passive decay apply throughout.

The standard fast suite now includes `tests/annoyance_stage_1.gd`. Deterministic checks cover both renderers, exact and near-boundary expiry, reductions through viewport input, clamping, zero-gain reactions, protected reactions, audio independence, and all-tier access. The authored and procedural comparison resets and compares the new streak fields so both simulations start with the same gameplay state.

Verification at runtime commit `0bc52ca` with comparison fixture `20c794b`. Godot 4.7.2 passed all 34 suites, using WASAPI for audio and the graphical renderer for the rendered checks. Stage 1 passed 470 checks and the rendered-edge audit passed 212 cases. The local workflow passed 19 checks. Python reported 32 passed and one skipped. The runner reported outstanding resources during automated shutdown in the behavior, Stage 1, Adobe next-reactions, and Adobe wake suites. This run did not assess normal-game shutdown or physical touch.

## Stage 2 inactivity and annoyance decay

The [approved Stage 2 plan](../plans/idle-stage-2.md) replaces the once-per-inactivity roll with weighted selection at the current inactivity stage. The controller uses the same inactivity clock for the 3, 9, 12 and 18 second thresholds. An active clip or protected reaction finishes before the next stage takes effect. Sleep begins once at the eligible handoff and retains the existing WAKE behavior. A short visual blend connects changing resting poses and preserves the current pose for hit testing at each step.

The normal scene uses its authored renderer for awake poses and the existing procedural sleep path when the blob is asleep. Both renderers sample the same new clip offsets and durations. Yawn uses the owner-approved pink mouth contour and 1.98-second timing, including the 0.5-second shudder at full opening. Microsleep, Fighting Sleep and Sleep Twitch join it as silent clips. Stretch, Humming and sleep-entry audio retain their existing cue routes and rejection or interruption rules.

The controller subtracts the difference of cumulative loss at the two ends of each frame. This charges the exact loss for time spent beyond the 3-second grace period. Stage 1 inputs, streak windows, reaction pools and audio attenuation remain in force. Tests compare the same elapsed intervals split into different step sizes, exercise all pools and handoffs, and check both renderers and audio behavior.

Verification at `8954313`. Godot 4.7.2 passed all 35 suites with WASAPI audio, including 149 focused Stage 2 checks, 470 Stage 1 checks, 120 animation-audio checks and 212 rendered reaction-edge cases. The local workflow passed 19 checks. Python passed 32 tests with one skipped. The normal-scene mouse smoke check used a synthetic pointer and the desktop visual comparison used 96 Yawn frames per renderer. Seven automated suites reported shutdown resources. A normal WASAPI game session exited cleanly. Physical touch remains unverified.

## Stage 3 sleeping-eye and Yawn polish

The [Stage 3 plan](../plans/animation-polish-stage-3.md) preserves the sleeping eyes. Both renderer settings use the same procedural face during sleep. Only the closed eye contour gets a screen-scaled antialiased edge, including during Sleep Twitch. In the 360-pixel comparison, the worst frame-to-frame coverage change fell from 6.00 to 2.19 pixel-equivalents in both settings. The before/after frames match outside the eye region.

On an actual Yawn interruption, the existing reaction starts at the poke. The face eases wide as the retained pink mouth shuts in 0.036 seconds, clears the eyes by 0.072 seconds, and reopens into the live reaction face by 0.18 seconds. The interpolation uses the reaction clock. Body motion and hit geometry stay in the existing reaction path, and the normal reaction handles audio. Resizing or starting another reaction clears the prior overlay. WAKE retains its immediate surprise.

The focused tests compare motion, hit results and audio with the same reaction without the overlay. The graphical sleep test draws steady sleep and Twitch at 288, 360 and 720 pixels in both renderer settings.

Verification at `b00058e`. The standard Godot run passed 36 suites with WASAPI audio, including 350 focused Stage 3 checks. The separately run graphical sleep-eye suite also passed and is now registered in the animation runner. The typography workflow passed 19 checks. Python passed 32 with one skipped. Seven automated suites reported resource warnings at shutdown. A normal sound-enabled WASAPI session exited with code 0 and no warnings. Physical touch was not tested.

## Stage 4 — Audio export hygiene

The Stage 4 PR uses the enabled event map to verify the release's approved audio. It leaves cue playback, timing, levels and source files intact. The manager still loads present disabled clips for editor audition and accepts their absence in exported packs. Release validation also checks the generated Godot and CureJe notices and fingerprints audio and scene content. A stale validation or raw export receipt requires a new check before packaging.

Disposable Godot 4.7.2 resource ZIPs reduced the Windows payload from 31 to 18 audio streams. Windows and both Android presets retained all 18 approved compiled stream hashes byte for byte. Each contained one complete CureJe MIT notice. See the [Stage 4 audio export plan](../plans/stage-4-audio-export-hygiene.md) for removed assets, source verification and platform limitations.

## Stage 4 — Android package identity

The identity reconciliation retains PR #15's separation of Android and Apple identifiers. Both Android presets use the existing WANDIEL Play identity. The Google Play update's catalog and presets agree on provisional code 4, above the verified signed code-3 bundle. The release tool validates the actual unsigned AAB and rejects Android exports under the frozen Alpha version. See the [Android identity notes](../release/ANDROID_IDENTITY.md) for privacy-control parity, signing and device checks still required before a release.

## Stage 4 — Android Privacy Policy restoration

The restored PrivacyHUD is Android-only and retains the code-3 flat label and bottom-right placement. Its control consumes native touch press, drag, and release, and rejects synthesized pointer events before they can also activate the Button. The game still receives touches outside the HUD through its existing input path. The control converts Android's display-relative safe area into HUD coordinates and refreshes on viewport changes and focus return. The focused tests inject touch and mouse events into the actual main scene, stub the browser handoff, and check scaling and nonzero window and content offsets. Native browser launch and Android system insets still need device verification. See the [plan and acceptance checks](../plans/android-privacy-policy.md).

## Stage 4 — Mobile touch and safe areas

On Android, the Sound and Volume controls share the Privacy HUD's conversion from physical display pixels to viewport coordinates. The layout applies the current insets to the HUD alone and refreshes on size changes, focus return and panel opening. It retains each control's size and the desktop layout. Native slider drags keep their original touch index, update the existing bus gain as the finger moves and save the final value once when the gesture ends. The GUI consumes those touches and ignores emulated pointer duplicates before they can trigger an extra activation. Synthetic tests cover all five sliders, edge clamping, cancellation, multiple fingers, mute, persistence and offset/scaled layouts. Actual Android insets and lifecycle delivery remain device checks. See the [audit and implementation plan](../plans/mobile-touch-safe-areas.md).


## November 21, 2026 — Privacy policy version scope

Owner authorized correcting and publishing the live privacy policy for the frozen iOS Alpha and future versions before the first internal TestFlight upload. Only the policy date/scope sentence changes: version 0.1.0 and later, unless replaced by an updated policy. Existing data-handling, platform diagnostics, children, support and change disclosures are preserved byte-for-byte. Static comparison verified the remaining policy is unchanged. No runtime, Android, release branch, tag or binary change is required; the iOS button opens the same remote URL. Publication and live verification follow the focused PR approval.

## Desktop landscape, Stage 1

The actual game window renders portrait, landscape and ultrawide with the same aspect-preserving stretch. An extremely short desktop window reduced the HUD to unreadable size. The native desktop window now has a 540-pixel minimum height while retaining the tested portrait and wide layouts. Resize still resets active motion and restores hit geometry. See the [landscape plan and captures](../plans/responsive-landscape.md#stage-1-capture-evidence). Mobile rotation remains a later stage.

## Manual landscape preview

The Android Volume menu can request a fixed Portrait or Landscape orientation on demand. The default stays portrait, and no sensor mode is enabled. The menu consumes the gesture before the existing gameplay input path. Windows rendered the same centered gameplay composition at 1920 × 1080 and 3840 × 2160. Native Android behavior remains to be checked, and iOS stays portrait pending a verified manual-only path. See [the updated plan and captures](../plans/responsive-landscape.md#stage-2--manual-mobile-orientation-and-desktop-preview).

## Manual orientation on iPhone

The development-only iOS preview reuses the Android Volume menu control. Godot's fixed orientation is independent of the iPhone plist allowlist. The preview starts in fixed Portrait and widens the generated allowlist to permit the player's landscape selection. The packaging check and synthetic menu tests passed. Confirm native rotation in Simulator and on an iPhone before shipping. See the [orientation preview plan](../plans/responsive-landscape.md#iphone-manual-orientation-preview).

### Settings and orientation preview (PR #52)

The top-left Settings menu separates the five volume controls from mobile orientation. The orientation submenu is available on Android and the iOS development preview. It restores the saved Auto, Portrait, or Landscape choice from the existing preferences file. Auto requests sensor orientation on initialization. The shared project still starts in Portrait before the HUD applies that choice.

Each submenu has a Back button. Native menu taps complete on the owning touch release. The button action is deferred so mirrored mouse input stays in the HUD when the submenu changes. Desktop still uses its existing window orientation and resize rules. The top-right sound toggle and Android Privacy Policy use their existing input paths.

Synthetic tests cover menu navigation, orientation requests, preference restoration, safe-area bounds, and isolation from gameplay. Device rotation and system orientation locks still need native validation.

## iOS Privacy Policy button (draft PR)

The flat **Privacy Policy** label in the bottom-right of the safe area now also appears on iPhone. `scripts/privacy_policy_button.gd` already handled placement, the release font, input filtering and the policy URL for Android. Its `_ready()` gate now accepts `_is_android() or _is_ios()`, where the new `_is_ios()` is `OS.has_feature("ios")`. Nothing else changed. Android follows the same code path as before, and desktop/Web stay hidden. The gate doesn't depend on `manual_ios_orientation`, so every iOS export of `main` shows the button.

`tests/ios_privacy_policy.gd` (fast runner group) repeats the Android test's checks with iOS simulated:
- label and footprint;
- portrait, landscape and narrow safe-area placement;
- open on native press only;
- drags, emulated and canceled touches consumed;
- no gameplay, annoyance or audio effect;
- an adjacent background tap still counts as a miss.

It also records the shared behavior that a second native press before release opens the policy again. The frozen Alpha's separate iOS script (PR #46) guarded against that. Porting the guard would change Android too, so it's left for a separate decision ([plan](../plans/ios-privacy-policy.md)).

A Mac preview export ran in the iPhone 17 Pro Max Simulator (iOS 26.5) and showed the button bottom-right, clear of the Settings and Sound buttons. A native tap, Safari handoff, return to the game and VoiceOver still need an iPhone check.

## iPhone launch screen without the Godot logo

Main's iOS export showed Godot's logo on the launch screen, on both the Simulator and an iPhone. The cause: Godot fills the storyboard `SplashImage` with its logo when the preset leaves the storyboard image slots empty. The approved Alpha fix (PR #49) is reused unchanged. The same transparent PNG goes in both slots, and the warm storyboard background is kept.

A disposable Mac export showed both generated splash PNGs change from the 800 × 600 logo to 1 × 1 with zero alpha. The storyboard is unchanged. In one source tree, the game PCK is byte-identical with the setting on and off. A Simulator cold launch after reinstall showed no logo, then the normal game. See [the plan](../plans/ios-launch-screen.md). The production preset in PR #53 needs the same two lines when the two PRs are combined.

## Production iOS export preset (PR A, draft)

`export_presets.cfg` now has a second iOS preset named **iOS**, next to the unchanged **iOS Orientation Preview**. The new preset copies the preview's resource filters, feature tag, icon, project-only export and iPhone-only arm64 settings. It changes two values. It uses the registered production bundle ID `com.littlebutterflyproductions.donttouchme`, which is already the App Store Connect app *Don't Touch Me - WANDIEL*, instead of the preview's `.orientationpreview` ID. Its minimum iOS is 15.0, ahead of Apple's April 2027 upload requirement; the preview keeps 14.0. The Team ID stays blank, as in the Alpha preset; enter it locally at export/signing time. Version and build fields are unset; the owner will choose them on the release branch. The existing App Store Connect 0.1.0 record and TestFlight build 0.1.0 (1) are not affected.

Because the production preset sets the same `manual_ios_orientation` feature, Settings → Orientation (Auto/Portrait/Landscape) behaves exactly as in the preview validated in the PR #52 Simulator and iPhone 15 Pro Max runs. The game itself still starts in fixed Portrait (`window/handheld/orientation=1`). `release/tools/configure_ios_orientation_preview.py` keeps its name and its single job, widening the generated iPhone `UISupportedInterfaceOrientations` list. It now accepts exactly two IDs, preview and production, read from the plist or from a single unambiguous `PRODUCT_BUNDLE_IDENTIFIER` in the generated project. Any other or mixed ID still stops without writing.

`tests/test_ios_export.py` covers this:
- the preview preset is unchanged;
- the production identity and iOS 15.0 minimum are correct;
- the two presets have the same content and orientation settings, and their bundle IDs differ;
- the script widens only the two accepted IDs and leaves unknown or ambiguous exports byte-identical.

A Mac export (Godot 4.7.2, Team ID set only in a disposable copy) produced byte-identical game packages for both presets. An unsigned Xcode 26.6 Release device build of the production project succeeded (arm64, MinimumOSVersion 15.0, iOS 26.5 SDK). Launch screen, the iOS privacy control and release presentation are separate pending PRs. No signing, upload or physical test of the production identity has occurred.

## Sleep Twitch test and window focus

On the Intel Mac, "Sleep Twitch animates through its full duration" failed in the first case only (288 px, authored setting), with 18–21 twitch frames against the required 31. It was a test-harness problem, not an animation or GPU-timing defect.

The test runs in a real window and steps the blob manually at 1/60 s. On macOS the window gains focus a few frames after launch. The game's focus-in handler calls `set_process(true)`, which is intended pause/resume behavior. So `_process` also advanced the first case by real frame time: `idle_time` ended at 24.44–24.51 s instead of 24.08 s. Later cases start after the focus event and were unaffected.

The test now sets `process_mode = PROCESS_MODE_DISABLED` instead of calling `set_process(false)`. The process mode gates `_process` even when the focus handler sets the flag back. The replacement is enough on its own; keeping both calls changed nothing.

**Verification:**
- 10 consecutive runs passed, every case with 33 twitch frames and 42 softened frames.
- The five previously passing cases produce byte-identical frames to the unmodified test.
- The fixed first case now matches the other 288 px case.

`blob.gd`, the assertions and the 0.54 s clip from the [Stage 2 plan](../plans/idle-stage-2.md) are unchanged.

## Audio shutdown cleanup in tests

Fourteen suites passed but printed Godot's exit report ("ObjectDB instances were leaked", "resources still in use"). With `--verbose`, every listed object was an audio playback or the sound file it held.

**Cause.** Godot 4.7.2 frees a stopped playback in two steps: the audio thread drops it on its next mix, then the main loop's `AudioServer` update frees it. The suites quit right after freeing the game, before both steps had run. It was not a leak during play: kept running a few more frames, every observed playback retired within 71 ms (1,765 in `release`). The fixed `create_timer(0.3)` waits several suites used did not help. In `audio_variation` all 18 playbacks were still alive after the timer, because startup time counts toward a headless run's first frame.

**Fix (test-only).** This reuses the approach from draft PR #10.
- `tests/audio_test_cleanup.gd` watches every audio manager through the SceneTree's `node_added` signal and records weak references to playbacks as `event_played` fires.
- At the end, `finish()` stops watched audio, processes frames until every recorded playback has retired, then quits. It fails with a message after 2 s, a failure bound and not a delay.
- 16 suites adopt it, and the six fixed 0.3 s waits are gone.
- `tests/audio_shutdown.gd` covers the helper, including a deliberate timeout.
- `tests/run.ps1` now fails on the two exit-leak lines instead of passing them with a warning.

**Unchanged:** the game, the audio code and normal application shutdown. Closing the window while a sound is still playing prints one playback and its file at exit. That is Godot behavior ([godotengine/godot#76745](https://github.com/godotengine/godot/issues/76745)), recorded in [the visible-shutdown notes](../plans/visible-audio-shutdown.md). See [the plan](../plans/audio-shutdown-cleanup.md).

**Verification.**
- The 16 suites plus the new test passed three runs each (Dummy, verbose) with no exit-time leak lines. Assertion counts were identical to `main`.
- In the full runner, all 42 Godot suites passed with the stricter check. The runner then stopped during Python discovery, because `Get-Command python3` returned three installs on this Mac and `-Python` can't use more than one; that limitation predates this change. Run separately, the 57 Python tests passed (3 skipped) and the 21 workflow checks passed.
- With CoreAudio (real output, windowed), all 17 were also free of leak lines. Separately, `audio_volume_controls` failed its check "HUD input leaves gameplay and cue tracking untouched" in 2 of 5 windowed CoreAudio runs, both on this branch and on unmodified `main`. It is a pre-existing flake unrelated to teardown, possibly the same window-focus effect as the Sleep Twitch test, and is tracked for a separate investigation. Dummy runs pass consistently.

## HUD tests and window focus

`audio_volume_controls` failed "HUD input leaves gameplay and cue tracking untouched" in some windowed CoreAudio runs, on `main` as well. It is the Sleep Twitch problem again. The test turns off the game's clock with `set_process(false)`, sets `idle_time = 1.8`, and later expects it unchanged. When the window gained focus mid-run, `blob.gd`'s focus-in handler (specified Alpha behavior: pause on focus loss, resume on focus gain) turned the clock back on. `idle_time` drifted by 26–35 ms. Everything else in that check stayed correct. Dummy runs are headless, or focus arrives later, so they passed. `manual_landscape` has the same pattern and failed the same way when a focus-in was sent.

#58's fix (disabling the node's process mode) does not fit here. The HUD under test is a child of the game node and would stop receiving input.

**Fix (test-only).** `tests/manual_blob.gd` subclasses the game script with a `_process` that does nothing.
- The affected game instance in each test gets it through `set_script()`, the same pattern these tests already use for the volume button.
- `set_script()` resets the root's scene-assigned script properties, so each test copies `main.tscn`'s `free_jump_enabled = true` across.
- Each test then sends `NOTIFICATION_APPLICATION_FOCUS_IN` itself, so the focus case runs every time rather than by chance.
- The game, HUD input, focus handling and every assertion are unchanged.

**Verification.**
- With the forced focus-in, `main`'s versions of both tests failed 3 of 3 runs and the fixed tests passed 3 of 3.
- Each fixed test passed 10 of 10 windowed CoreAudio runs and 3 of 3 headless Dummy runs.
- `tests/run.ps1 -Mode audio -AudioDriver CoreAudio` passed all 11 suites.
- The full runner (Dummy) passed end to end: 42 Godot suites with the exit-leak check, 57 Python tests (3 skipped) and 21 workflow checks. It was given an absolute `-Python` path because of the separate multiple-`python3` runner issue.

## Privacy Policy button: one open per touch

The shared `scripts/privacy_policy_button.gd` called `OS.shell_open()` on every native touch-down. A second finger landing on the button while the first was still down opened the policy again, on Android and iOS alike. The iOS test even recorded that as expected (four opens), and it reset the counter afterwards.

The button now reuses the single-touch pattern the mute button already ships. `touch_index` remembers the first finger, which opens the policy once. Further touch-downs are ignored until that finger's release or cancellation clears it. Focus loss and hiding also clear it. On a device, opening the browser always backgrounds the app, so a lost release can't leave the button locked. One-finger taps, drag and emulated-mouse consumption, `Button.pressed` activation, placement and gameplay isolation are unchanged.

Both `tests/ios_privacy_policy.gd` and `tests/android_privacy_policy.gd` now check:
- a second and third finger don't reopen;
- releasing an extra finger doesn't free the tracked touch;
- a later tap opens again;
- cancellation, focus loss and hiding each end the tracked touch.

The iOS test no longer resets its counter. Against the old script, the six new checks and the final count fail on both platforms.

## Movement continuity (0.1.1)

Plan: [plans/movement-continuity.md](../plans/movement-continuity.md). Merged to `main` in [PR #65](https://github.com/miguelxhubgitty/dont-touch-me/pull/65) (merge commit `2c99276`). Not yet in a public build.

Before this change, an accepted poke always called `begin_reaction`, which rebuilt the new reaction from the body's current x (clamped to 190 … width − 190) and the floor height `anchor.y`. Poking a jumping blob therefore dropped it to the floor in one frame (up to 175 px). WAKE could drop 100 px, RECOIL 18 px, and a slide or the offscreen-return glide just stopped. The clamp also teleported a blob that was at rest: a free jump from the middle of a 720-pixel screen lands at x = 590, and the next poke moved it to 530 before anything else happened. Below 380 logical pixels wide the clamp band is inverted, so every reaction began 10 px off-centre.

Now:

- `reaction_locked()` in `scripts/blob.gd` is true during RUN, BOX, the JUMP return glide and the four `PHYSICAL_MOVEMENT` reactions: SLIDE, JUMP, RECOIL and WAKE. In each of those, the squash or recovery lasts to the final frame in both the procedural envelope and the authored scale track, so the lock covers the whole reaction. `touch_at` still does all its scoring and audio for a locked poke; it just doesn't choose a new reaction. Nothing is queued. This is the same treatment RUN and BOX already had.
- `begin_reaction` starts from the body's real x. Only SLIDE and procedural JUMP destinations go through `_stage_x`, whose margin shrinks to half the width on narrow screens, so the band never inverts. If the clamp makes the blob travel the other way, `direction` follows the travel.
- Because the reaction is no longer cancelled, `jump.land` plays once when the jump really lands. Resize still cancels everything.

`tests/movement_continuity.gd` pokes each movement every five frames in both renderers at 300, 360, 720 and 1280 pixels. It compares position and displayed scale against an untouched twin, checks that the next poke starts with no step, and covers stage-band destinations, rapid tapping, single landings, resize cancellation and expression reactions staying interruptible. Assertions that used to expect an interruption were updated in `annoyance_stage_1`, `adobe_wake`, `jump_unbounded`, `adobe_reaction_hits` and `release`.

Not changed: small on-the-spot offsets (SHAKE, STOP, the Yawn beat, Sleep Twitch) still carry into the next reaction, and Humming's up-to-9 px lift still drops to the floor on a poke.

**Follow-up (in review, `claude/recoil-contact-0.1.1`).** The architecture audit found that pokes during RECOIL made no sound. `touch_at` plays the current reaction's contact cue, but `audio/blob_events.json` had no `recoil.contact`, so `play_event` found nothing. Before PR #65 that didn't matter, because a poke during RECOIL started a new reaction with its own contact sound. Now RECOIL is locked for its 0.9 s, so those pokes were silent. The new `recoil.contact` reuses `tap_success.wav` at `slide.contact`'s settings (−16 dB, 0.3 s); no new audio. `movement_continuity` now checks that every locked movement has an enabled contact cue and that each locked poke plays it unless the 0.1 s contact cooldown applies. It also moved to the `fast` group, so every code PR runs it in CI. The new check then caught the same gap in the offscreen return glide: the glide runs after JUMP's `reaction` has been cleared to NONE, so `contact(reaction)` played nothing. `touch_at` now passes `Reaction.JUMP` while `jump_returning`, the only code change in this follow-up. `tests/audio.gd` checks that the audio manager's `REACTIONS` names match the `Reaction` enum one for one, because the audio code looks them up by enum index.

## Web: Polygon2D WebGL warnings

The 0.1.1 Web build (release/0.1.1) filled the browser console with `WebGL: INVALID_OPERATION: bindBuffer: element array buffers can not be bound to a different target` and `bufferSubData: no buffer`, about 256 times until Chromium stopped reporting. The published Alpha logged none in the same browser and engine.

Cause: a Godot 4.7.2 engine bug, [godotengine/godot#124726](https://github.com/godotengine/godot/issues/124726), fixed for 4.8 by PR #124764 and not in any 4.7.x release. When a `Polygon2D` redraws with the same number of vertices and indices, it updates its mesh in place through `mesh_surface_update_index_region`. In the Compatibility renderer that function binds the index buffer to `GL_ARRAY_BUFFER`. Desktop OpenGL allows this; WebGL refuses, so the index update is silently lost. The authored renderer (`scripts/blob_animationplayer.gd`) draws the eyes and the yawn/startled mouth as `Polygon2D`, and they redraw when their shape changes (humming squint, yawn) or when they are shown again. The Alpha drew everything with `draw_colored_polygon`, which is a different path.

Evidence: a WebGL probe injected into a scratch copy of the build recorded the same index buffers (created on frame 1 and bound as element arrays every frame) being bound to `ARRAY_BUFFER` by one engine function, followed by the failed upload.

Fix: `scripts/flat_polygon_2d.gd` draws a filled polygon with `draw_colored_polygon`: the same triangulation and the same per-vertex colour as `Polygon2D`. (`Polygon2D.antialiased` is stored but never used by 4.7.2's drawing code.) At startup the authored renderer swaps the two eye `Polygon2D` nodes for it, keeping their names so the AnimationPlayer's `Left`/`Right` tracks still resolve, and creates the mouth with it. `scenes/blob/blob.tscn` is unchanged.

Verification:
- A scripted Web run through every reaction, special idle, sleep and wake, the Settings screens and audio: 0 conflicts, 0 failed uploads and no WebGL warnings. The baseline hit the probe's caps under the same run. Headless Edge: baseline 256 warnings, fix 0, Alpha 0.
- 65 desktop frames (every reaction at three points, humming squint, yawn, startled blink, asleep) are pixel-identical before and after, and the 20 store screenshots regenerated byte-identical.
- `tests/adobe_playable.gd` now fails if any `Polygon2D` remains in the shipping scene, or if the replacement eyes differ from the authored polygon, colour or position.

First fixed on `release/0.1.1` (commit `9c93cf5`); this entry and the fix are backported to `main` unchanged. When the project moves to Godot 4.8 or later, the swap can be removed.

## Gameplay scenario runner (PR #81, 2026-12-03)

Why: agents were checking gameplay either with one-off test files or by watching the game with computer control, which is slow, costs screenshots and cannot be replayed exactly. A scenario is now a small JSON file that puts the real game in a known state and asserts what happens: `pwsh -File tests/run.ps1 -Scenario <id>`.

How it stays honest: both random generators are seeded after the scene is ready; time only moves in exact 1/60 s ticks through `advance()` (the manual test subclass stops real-time processing, so window focus can't advance it); pokes are real Godot touch or mouse events pushed into the viewport, so they go through the same hit rules as a player's finger. Forced setups (`arm_idle`) are labelled in the trace. Each fixture can be repeated in one process and the traces must match exactly.

Safety: Godot keeps settings and future saves in `user://`. Tests already ran in a temporary profile, but on macOS `user://` follows HOME rather than the variables the runner changed. `run.ps1` now moves HOME on macOS as well, and `tests/profile_guard.gd` stops the whole test run unless `user://` is inside the temporary profile.

Lesson: the first run "failed" on two of my own expectations, not the game. Stage AWAKE arrives one tick after 3.0 s because repeated float additions land just under 3.0, and annoyance decays more slowly than I had guessed. The fixtures now assert the real values, which also pins the decay formula.

## Local save foundation (PR #82, 2026-12-03)

What: `SaveStore`, the game's first autoload, owns `user://save.json`. Features register named, versioned sections; the store reads, validates, migrates and writes them, and knows nothing about gameplay. No feature registers anything yet, so the current game never creates the file. Audio and orientation settings stay in their own `.cfg` files, untouched.

Why JSON: `JSON.parse` never builds engine objects from a file, the file is readable, and validation is explicit per section.

Safety model: nothing the store cannot read or does not understand is ever overwritten or deleted. Damaged files are renamed to `.unreadable`; a save from a newer game turns saving off for the session; newer and unknown sections are written back as read; a section that fails validation is kept beside the fresh one as `<name>.unreadable`. Writes go to `.tmp`, are re-read and checked, then the old file becomes `.previous` and the temp file takes its place.

Lesson: a mutation check showed my planned rule ("only trust the temp file when save.json is gone") was never exercised. Thinking it through, a complete temp file can only exist after an unfinished write, so it is always the newest save; loading it first is both simpler and safer. Also, `JSON.parse_string` logs an engine error on bad input; `JSON.new().parse()` reports quietly, which matters because damaged saves are expected input.

**Independent review addendum (2026-12-08, independent review):** Because `SaveStore` is an autoload, Godot executes `SaveStore._ready()` after `SceneTree._initialize()` unless the autoload node is freed before quitting. `tests/profile_guard.gd`, `tests/scenario_runner.gd`, and `tests/save_store.gd` now enforce `DTM_TEST_PROFILE` synchronously in `_initialize()` and free `root` children on refusal. In `scripts/save_store.gd`, a recovered `save.json.tmp` is immediately promoted to `save.json` during `load_save()`, `_covers()` checks `.tmp` against both `save.json` and `.previous`, pre-migration backups copy from `_loaded_from` when recovering from `.previous`, failed pre-rename writes clean up `.tmp`, and `parse_file()` enforces finite positive integer section versions.

## Customization C1: attachment prototype (PR #83, 2026-12-03)

What: a cosmetic attachment system with one placeholder hat, equipped only by tests and scenarios. Gameplay names an `asset_id`; `assets/customization/asset_map.json` resolves it to a texture and pivot, so approved art can replace the placeholder by editing the map and the file only.

How both renderers agree: anchors are body-local points (the same space both renderers use; the eyes sit at y = -113). In the authored renderer the hat is a child of the AnimationPlayer's `Breathing` node, so it inherits every reaction transform for free. In the fallback it is drawn inside the blob's own `_draw` while the body transform is set. That placement also solves layering: a child node would draw after the parent's `_draw`, in front of the sign and box; drawing inside `_draw` puts it between the face and the props.

Why placeholders can't ship: the PNG lives under `tests/`, already excluded from every export preset, and the catalog refuses non-shippable entries in release builds. The release asset gate also fails on placeholder entries.

Lesson: `queue_free()` leaves a node in the tree until the frame ends, so an "unequip removes everything" check failed until the sprite was also detached immediately.

## Restart scenarios (2026-12-08)

What: the scenario runner can now relaunch the game. A fixture with `restart` steps is split into segments and each segment is a separate Godot process in the same temporary profile ([plan](../plans/gameplay-scenario-runner.md#restart-scenarios-2026-12-08), `play_relaunched()` and `end_process()` in `tests/scenario_runner.gd`). Two fixtures, `save_restart` and `save_recovery`, check `SaveStore` across quit, mobile background, forced stop, an interrupted write, a damaged save and a save from a newer game.

Why a new process: `SaveStore` reads the file once, in `_ready()`. Calling `load_save()` again in the same process would test the reader, not a relaunch, and would miss what really happens on exit (which notifications fire, whether the timed write ran).

Decisions: the parent process plays nothing for such a fixture, so its own `SaveStore` stays idle and cannot write into the profile. `save_fixture` turns saving off in the current process before installing files, otherwise the exit flush would overwrite them. Saves use a runner-only `scenario_probe` section because no game feature registers one yet; C2's `customization` section will be the first real one.

Lessons: autoload names are not identifiers in a `--script` SceneTree, so the runner reaches the store as `root.get_node("SaveStore")`. A normal quit flushes twice over (close request and exit-tree), so the quit case alone cannot prove the close request; the mutation check removes both, and the `background` case (pause, then killed) is the one that isolates a single notification.

## Customization C2: inventory, equipment and persistence (PR #87, 2026-12-08)

What: the player's items now have a home. `items.json` defines items by stable id; `inventory.gd` holds the rules as pure functions; the `Customization` autoload joins them to the asset catalog and saves a `customization` section through `SaveStore`; the blob wears whatever is equipped and visible on launch and on every change ([plan](../plans/customization.md#c2-implementation-record-2026-12-08)). Nothing grants items yet except tests.

Why three parts: item ids are what saves remember, so they must outlive any art; fit and look belong to the asset map; ownership rules should be testable without files. `inventory.gd` takes `lookup` and `available` callables, so its tests use a five-item fake catalog.

Data loss: I first planned a validator that checked every entry. Then one odd count from a newer game would set the whole section aside and the player would see an empty wardrobe. The validator now checks only the containers; entries are judged when used, kept when not understood, and `grant` refuses to overwrite a count it cannot read.

Export: Godot 4.7.2 already ships `.json` under `all_resources`, so this was about making it explicit and checked. The real release inspector now fails a pack whose customization JSON is missing or differs from source.

Lesson: the blob reaches the autoload by path (`/root/Customization`), because the scenario runner preloads `main.tscn` before autoloads exist and a bare autoload name would stop every test script from compiling.

Review fix (same PR): `Customization` called `SaveStore.set_section()` and ignored the answer. With a `customization` section from a newer game (read-only) or a save file from a newer schema (saving stopped), a grant or equip changed memory, showed on the blob and reported OK, then vanished on the next launch. Changes now happen on a copy and are kept only if the store will write them; otherwise `SAVE_REFUSED`. Note that `set_section()` alone was not enough: with a newer save file it still returns true, because that file is guarded by `saving_enabled`, so both are checked. A mutation that restored the old line failed the suite and `customization_newer_save` step 5; a partial fix checking only `set_section()` failed the newer-file cases.

## C3 Wardrobe Windows continuation

The first real-touch scenario found the tile center below the scroll clip. The flow container only
reports its wrapped height after layout, so the scroll area now reacts to content minimum-size
changes. The fixture also caught a GDScript runtime error from using a void refresh call as an
expression. The menu now schedules that refresh explicitly and disabled controls ignore activation.
The Windows checks exercised the stock hat, None, save refusals, actual process restarts, and the
isolated launcher. No artwork or release changes were made. [PR #89](https://github.com/miguelxhubgitty/dont-touch-me/pull/89)

## C4 room placement

The room now reads the saved floor placement through Customization. It draws one test stool
and keeps its viewport anchor independent of the blob. The existing save gate accepts or refuses
the proposed placement before the room updates. Empty preserves an ID this build cannot show.
The restart fixture also keeps the worn hat in place while removing furniture.

The first rendered review showed the authored renderer still drew the title over the hat.
It now uses the same title visibility check as the fallback renderer. Neither attachment
coordinates nor movement rules changed.

The visual follow-up separates the gear and speaker from the two bottom customization controls.
The first upward Furniture panel obscured part of the blob in landscape, so its choices now sit
side by side. The stock stool's measured artwork bounds exclude transparent padding when
calculating its size and foot anchor. Both shadows share the original blob floor baseline.
The developer meter remains below the controls. Review captures use the existing placeholders.

C4 depth follow-up: the stool's visible artwork is about 214 px wide in the portrait
capture and 218 px in landscape. Fit and visual draw order are item data. A test temporarily
places the stool in front of the blob and overlaps its silhouette, then sends a real poke.
Neither that case nor background placement introduces collision or a movement axis.
Autonomous chair or bed activities remain in the design section for review.

The annotated layout moves placement anchors out of the horizontal travel band. The upper
zone draws behind the blob, the lower zone draws in front, and the upper center is reserved
for a future window. The stock stool is smaller and placed in the lower zone. Tests switch
to an upper anchor and also overlap a lower stool with the blob to exercise input through it.

## 2.5D room movement developer prototype

PR #84 is the baseline for both renderers. The spatial playtest keeps the reaction clock and curves in `scripts/blob.gd`, separates scripted lift from local pose effects, and composes optional perspective and manual lift outside the artwork. `scripts/spatial_movement.gd` moves the blob toward a ground target and releases control to the reaction controller on a hit. The stool's logical approach anchor lives alongside its existing art pivot in `assets/customization/room_layout.json`. The room compares ground rows for painter order, so manual or scripted lift cannot swap the blob and stool. The spatial suite exercises both renderers through actual routed input in portrait and landscape.

The review revision uses ground distance to advance one hop cycle across all movement sources. Walking suspends special idles, and its last lift settles when movement ends or a poke starts a reaction. Wandering picks from bounded room lookouts on a separate random stream, pauses to observe, and yields to sleep without resetting the idle clock. Both the actor and stool use the same near and far scales. Furniture allows for the largest scale when fitting its stock sprite so changing perspective leaves its ground and approach anchors in place.

## Bed sleep activity

The developer bed uses the existing sleep decision and spatial walk. Mattress contact is projected from the furniture art, keeping it aligned under viewport and perspective changes. Entry and exit add a transient offset to the displayed actor. This preserves the existing reaction clock and hit path when a poke interrupts the activity. The stock-art catalog contained no cleared bed, so review uses a non-shippable geometry placeholder.

The navigation revision rasterizes configured X/Z footprints into an AStarGrid2D and checks the continuous segments between waypoints against the same footprints plus clearance. A straight path skips the grid search when clear. Route length decides the bed's approach and paired entry; a footprint or room-bounds change invalidates paths. The overlay draws the floor data and projected entry contacts without handling input.

## Persistent room arrangement

Each committed placement has an ID distinct from the furniture catalog entry and retains that ID when moved. The Arrange preview is separate from the rendered layout; a successful SaveStore transaction is the only path that updates the visible pieces and occupied floor space. The bed activity can therefore replan to the original placement while approaching, and can keep the previous landing target during a smooth exit after a move.

## T02 first discoveries

The room controller reports accepted input and Humming completion before clearing the pose. The handbook reads the shared simulation clock. Muted audio, the renderer selection and the developer controls play no part in awarding a discovery. The existing idle selection consumes a request only when Humming is eligible.

The reward path stages the Sleeping receipt and the inventory together under the native profile lock. SaveStore publishes both sections after promoting the envelope. A repeat reads the existing receipt, and a pre-owned Nightcap keeps its count. The [playtest](../plans/t02-discovery.md) describes how to exercise the loop.

The owner’s first launch found a cache with missing imports. Missing speaker and gear SVG imports prevented the HUD scripts from loading, so the Handbook never registered. The launcher now runs an incremental import on every launch, and the regression fixture exercises the discovery flag with a pre-existing cache missing its SVG import. The rendered Windows startup showed the Handbook button and opened its menu in portrait and landscape.

## M2 companion playtest

The rest clock uses visible room time and shares the sleep decision with wandering, the bed, and T02 requests. Natural waking opens the eyes and uses the bed's existing exit, while a body poke still runs the normal reaction. The first prototype uses no player-facing energy display.

The duet uses the existing HUD input path, shared humming motion, and provisional two-tone audio. One SaveStore commit makes the memory and chosen tune visible together. The untimed playtest variant keeps the call cadence and lets the player answer or pass without a reply deadline. The longer M2 Handbook scrolls above its fixed Back button on short windows. See [the M2 playtest](../plans/m2-companion-playtest.md).

## M3 Store and Handbook

The Store pauses the hidden room until Meet or Skip. The room hint calls the existing Humming request and waits for the actual observation. T02 still commits discoveries and rewards together. A separate first-visit choice in the same save section lets a guided visit resume its hint and lets a skipped visit return to the room. Help opens the Handbook, and replay follows the normal Humming cue while reading the existing profile.

The Handbook keeps its section index and Back control above and below the scrolling content. Its Activities and Preferences read M2, Items reads Customization, and Memories provides an entry point for a future story. See [the combined playtest](../plans/m3-handbook-playtest.md).

## M0–M3 playtest follow-up

The Furniture menu refresh now checks effective tree visibility. A direct tile click can hide its parent and open Arrange while the button is still emitting its signal. The hidden menu leaves those buttons intact until the next visible refresh. Furniture and Arrange reuse the opaque Handbook panel style. Placement help tells the player to select an item and start the drag on the floor.

Arrange temporarily hides discovery cues and restores pending progress feedback on return. Autonomous duet offers wait while a discovery cue is pending. A newly earned discovery can withdraw an open offer before acceptance. Refusals explain when to retry, and the timed duet has larger controls and a higher-contrast reply marker. The changes use the existing timing, consent, save and reward paths.

## UI redesign milestone

The [approved board](art-references/ui-cream-charcoal-concept.png) informed the shared [room theme](../scripts/room_ui_theme.gd). The dock only presents registered menu entries. They open through the existing shared panel and touch handler, so switching from Handbook to Activities or Help activates one page. Activities uses the existing Humming receipt, and Wardrobe and Room keep their inventory gates. The Handbook and all illustrated tiles read existing records.

The UI uses a bottom dock in both orientations. The wide panels open beside the room. The reply panel moves clear of the blob on short viewports so accepted pokes can still interrupt a duet. Observation hides the HUD without pausing the room, and reduced menu motion uses the existing settings file. The [review playtest](../plans/ui-redesign.md) describes the layout and save-continuity checks.

## Annoyance, trust and affection

The UI redesign retained the original annoyance meter but reduced it to an eight-unit strip. The diagnostic again shows the live game value with its label and safe-area placement. Annoyance and its decay remain in the blob controller. The relationship reads that value to allow, postpone or refuse proximity. Spontaneous and requested duets keep their established zero-annoyance rule. The room never requires a poke to advance comfort.

[Relationship](../scripts/relationship.gd) stores a completed slow approach and an honored boundary in a versioned SaveStore section. The existing T02 Personal Space and completed duet records can satisfy the second part of comfort without copying receipts or writing additional reward data. Current consent stays transient. Accepted pokes cancel the gesture before the existing reaction logic. Both renderers read the same gentle gaze and eye changes, and ongoing special idles finish before the next step becomes available. See the [design and playtest](../plans/relationship.md).

The owner approved integration of [#103](https://github.com/miguelxhubgitty/dont-touch-me/pull/103) after the bounded acceptance check and polish. Passive discovery notices leave the approach available, and an eligible voluntary welcome has priority over a new duet offer. The polish also adds a visible retry label and a deeper contact lean with a gradual release. The [verification record](art-references/relationship-playtest/README.md) documents the portrait checks and regression scope.

## Ordinary Windows player activation

The [player playtest](../plans/pre-m4-player.md) starts from the same controller and SaveStore as the diagnostic launch. The Windows source entry opens the approved gameplay when the bed, stool and Nightcap resolve. Diagnostic movement, approach, perspective, paths, meter and seeded stock hat use the existing isolated profile guard. Muted Humming and the two consent paths use the same cues.

The first implementation committed starter furniture during autoload startup. That made the Store mistake a clean profile for a returning visit. Starter ownership now commits after Meet or Skip, or once on entry for a returning profile. Existing counts and placements stay intact. The Sleeping receipt still publishes with its earnable Nightcap in one commit.

Arrange now accepts pointer drags and an explicit Position and Place here flow through the same preview, footprint, occupancy and save checks. Select an existing floor piece to reposition or remove it. The focused Windows capture also exposed dock text clipping and an initial Nightcap gap. The shared dock now sizes labels within their cells and the stock cap has a playtest fit adjustment. Final proportions and visual review remain separate.

## Pre-M4 room and companion content

The [content pass](../plans/pre-m4-content.md) adds a move-in cap and floor mat, plus discovery rewards for the full Stretch and a completed duet with a player reply. The duet's first receipt, inventory grant and memory share one SaveStore promotion. The new fields are additive. A previously saved completed duet is sufficient to recover the first table once. The worn scarf uses the existing deforming Neck anchor. The mat uses the same projection and placement checks as furniture and stays outside the obstacle map.

The first eligible offer after relaunch can name a saved tune or learned preference. It uses the existing offer, refusal and interruption rules. An accepted Humming request can complete before an automatic opening walk. Pending consent, purposeful walking and rest remain governed by the existing scheduler. Eye movement during lookout pauses and Stretch, softer floor shadows and box outlines, and distinct duet tone envelopes make those behaviors easier to read.

## Physical contact and approach framing

The owner playtest called for petting directly on the blob. The [contact and camera candidate](../plans/contact-camera.md) recognizes quick pokes on release and separately tracks a held rub through the visible body. The hold records the consent active at pointer-down and checks the existing readiness again before petting begins. Holding still and rubbing without consent leave both annoyance and trust alone. The established contact lean now sustains while the gesture is active and eases out from its current pose on release.

Approach steps ease the room viewport transform toward the blob. Body hits invert that same transform and the room HUD uses its existing screen-fixed layer. Leaving the room view, losing focus or resizing releases capture and restores the base view. The existing reduced-motion setting also keeps the base view. The [Windows captures](art-references/contact-camera/README.md) accompany the input, persistence and layout regression results. Sleep-entry continuity remains a separate animation follow-up.

### Owner revision to contact and camera

The first camera followed relationship phases and pulled back automatically during refusal. The revised [#106](https://github.com/miguelxhubgitty/dont-touch-me/pull/106) only changes the selected distance through Closer and Farther. Refusal uses a short route through the existing obstacle map and walking pose when the blob is free to move. The fixed room framing leaves that movement visible. The duet bubble uses the projected body position at either distance, and Arrange shows the original full floor while placing items.

During petting, horizontal and vertical strokes drive a damped rock and squeeze. The new expression curves the eyes and uses the same pose in both renderers. Initial captures showed the curves thinning into lines. The revision renders a fuller curve with enough height to read even in the wide layout. Reduced motion removes the rock and zoom while keeping the curved expression. [Windows evidence](art-references/contact-camera/README.md)

### Distinct framing and repeat contact

The follow-up owner test still read the approach as marker movement. The earlier first zoom was about 6.5%, and repeating an approach could select the same target. The marker is gone. Each enabled control selects the next of three scales. The camera anchors its framing when the player goes closer, then stays there while the blob moves. Reduced Motion applies a selected view immediately and omits petting rock.

The previous 18-second answer timer also applied to active petting. The active pose now passes control back on release, interruption, or an explicit withdrawal because the blob is no longer available. If it is still willing, it can ask for one repeat with a taller, open-eyed pose. An uninvited rub uses a short look away and a readable refusal cue, which restarts on each distinct gesture. This keeps existing consent and save rules and leaves protected reactions and sleep intact. [Windows evidence](art-references/contact-camera/README.md)

### Making consent reachable

In an independent desktop playtest, six Closer attempts produced no consent. The causes were structural, not tuning. [`_can_move_closer`](../scripts/relationship.gd) required a camera step to remain, so after one approach the closest view disabled Closer in the idle room. [`begin`](../scripts/relationship.gd) also treated "busy" like "unwilling" and entered the 18-second request for space while the blob merely walked. Meanwhile the room caption at the closest step said "Give it space before trying again" whatever the real state was.

The fix separates distance from approach. It also gives busy states a short, explained hint that keeps the approach ready. Captions now come from one ordered reason function, `_mood_reason`/`_busy_reason`/`_trust_reason`. A refusal states the matching retry step. Within a request for space, the trust lesson ("choose Farther") outranks the refusal walk's own movement. Otherwise the line told new players to wait for a walk that the refusal itself had started.

Camera containment (`_framed_shift`) clamps the zoomed shift so that a ground-anchored frame stays between the top inset and the prompt. This replaces the earlier fixed framing, as owner priority 3 directs. A scenario now plays as a new player following only the on-screen lines, with the scheduler running. It reaches the invitation after about 15 seconds. Discovery notices now queue behind an active approach line instead of competing with it.

The desktop session then exposed what the scripted scenario had not: the walking bounds let the blob reach the window's side, where no room-limited pan can contain it. Rather than change movement, the room geometry draws its wall and floor beyond the window. `_clamp_shift` then lets a close view pan into that margin. Repeated runs found three smaller issues: a perspective-enlarged blob at the front of a portrait room, caption height feeding back into the framing, and a stale line beside offers. The fixes are `_fitting_extra`, a fixed prompt reserve, and a refresh while the room is hidden.

The owner then approved correcting the walking bounds. Furniture placement, routing and the blob's own walking all used one rectangle, so narrowing it would have made beds placed against a wall unreachable. Instead, [`SpatialMovement.visible_step`](../scripts/spatial_movement.gd) limits only free walking: wander legs and the refusal retreat. The limit depends on depth, from the widest reaction pose (the puffer huff) times the perspective scale, so the back of the room keeps its width. Furniture routes keep the whole floor. A blob already outside the band is drawn back by at most its step, so it never jumps. One failed attempt is worth recording. The old 432 × 768 relationship view is smaller than any logical game size. In it, a 136-pixel offer bubble and a mid-room blob cannot both fit at the full view, and the prompt's hop over the blob's head collided with the bubble. The new scenario runs at 720 × 1280, and free walking now also stays out from behind Closer and Farther, so that hop is no longer part of ordinary walking. The camera now holds the view chosen at each step change ([`_update_view`](../scripts/relationship.gd)) instead of re-deriving it from the original focus every frame. It reframes only when an offer opens or closes, because a bubble above a blob that fills the closest portrait view has nowhere else to go.

The last owner adjustments changed where the safety margins live. The rest clock in [`companion_rest.gd`](../scripts/companion_rest.gd) ran independently of any interaction, so an invitation could start a few seconds before drowsiness and lapse; the desktop playtest saw this three times. Two rules now share that clock. [`near_sleep`](../scripts/companion_rest.gd) withholds every invitation the blob makes itself in the last 18 awake seconds. [`Relationship.holds_rest`](../scripts/relationship.gd) pauses the countdown while an approach it accepted plays out, capped at 36 seconds so rest always comes. Withdrawal is untouched because it never depended on that clock.

Sizing the walking band for the widest reaction cost portrait more than half its front floor for a pose that lasts about a second. The band now covers the walking and idle poses, measured at 126 pixels at most. [`keep_pose_whole`](../scripts/spatial_movement.gd) shifts the whole reaction path inward whenever a displayed pose would cross the window edge. Measuring every frame of first-minutes showed contact leans and refusal turns also reach about 160 pixels, so the push covers them generically instead of listing reactions.

Finally, [`view_step`](../scripts/spatial_movement.gd) keeps close-step walking inside [`held_view_rect`](../scripts/relationship.gd), so the camera never has to pan after the blob. Before this, the same scenario panned the held view 36 times. Each new test was run once with its fix removed, to prove it catches the regression.

Codex's review of `888a3ae` found that the edge push ignored furniture. A wide reaction beside a bed shifted the anchor straight into the bed's footprint, and afterwards no route to any anchor could be found. Physical reactions were always kept separate from navigation, but this push was new movement, so it now uses the same rule as walking: [`keep_pose_whole`](../scripts/spatial_movement.gd) asks [`RoomNavigation.walk_step`](../scripts/customization/room_navigation.gd) how far the anchor and the reaction's destination may slide, and moves no further. Writing the regression exposed a second fault. Because the push ran on every frame, it also fought furniture routes, which may use the whole floor, so an approach near the window edge never arrived. Routes and the bed approach are now exempt. The new [`check_furnished_edge`](../tests/room_arrangement.gd) reproduces both faults when the fix is removed. Hosted CI then exposed an older fault from `888a3ae` that had passed once by chance. At a Closer step, [`view_step`](../scripts/spatial_movement.gd) removed the forward part of a step but kept the sideways remainder. `move_toward` shrinks that remainder by a constant fraction each frame, so the blob never arrived, and the "blocked" test, which needed an exactly zero step, never fired. A leg now ends once less than half of its step survives the limits. The view limit also uses the framed rectangle with headroom, so the held view has no reason to pan. My first attempt at a repeat runner reported 42 clean runs that never executed: the test script had a parse error, and the grep filtered the error out. The runners now pass script errors through.

## Full test run: suites leaking state into later suites

The `full` run after #105 and #106 merged failed in `manual_landscape` with leaked audio objects, and passed when run alone. The suites in one run share a test profile. `save_store` checks that the save store leaves the settings files alone by writing `muted=false` to `user://audio_settings.cfg`, which turned sound on for every later suite. `manual_landscape` then played sound and quit without draining it. `save_store` now puts the settings files back as it found them, and `manual_landscape` drains its audio through `audio_test_cleanup.gd` like the other audio suites. Either change fixes the failure by itself.

With that fixed, the run got further and failed in `adobe_sign_box_run`, a pixel comparison that also passes alone. `spatial_movement`, `bed_sleep` and `room_arrangement` save through the `SaveStore` autoload, so `user://save.json` kept a hat equipped and a stool and bed placed, and the rendered suite drew the blob in a hat. Those three suites now call `tests/save_test_cleanup.gd` before quitting: it closes the save profile (one last flush, then no more writes, including the one on exit) and deletes the save files. I first blamed a concurrent rendered run for that failure. A rerun with nothing else running failed the same way, which ruled that out.

## Autonomous room activities: reading and zoomies

Batch 1 of the [room activities plan](../plans/room-activities.md) adds one small controller, [`RoomActivities`](../scripts/room_activities.gd), owned by `SpatialMovement`. It starts from wander `REST`, steps a phase machine, and layers a pose over the existing one, so both renderers show it without new animation data. Reading reuses furniture routing and a new `reading` block in the layout. Zoomies reuse lookout routing at a faster speed. The book and speed lines are drawn in code.

Most of the debugging was in the zoomies. Seeded route sweeps showed about half the seeds failing, for two separate reasons. First, a leg whose last waypoint sat past the walking band or the held view never arrived: the band clamp removed the forward part of each step, and the dash ran on until a test poke ended it. Legs now end when they stop making progress or run over their time. Second, single frames moved faster than the dash. Splitting the frame showed the movement step was exact; the sideways jump came from `keep_pose_whole`, which pushed the stretched dash pose back inside the window. Moving the lookouts 36 px inside the band removes the push, and the test now checks the push never fires during a dash. The relationship's ambient-width metric excludes activities, because the whole-window check still covers them.

Running all discovery scenarios found a scheduling regression: in `player-memory`, an activity starting just before the returning duet offer pushed the offer out of its window. Activities now wait when an offer or welcome is due within 13.5 s. This rule and the companion-only start are recorded in the plan as deviations awaiting approval. A passing run printed nothing, which once looked like a run that never executed; the scenario now prints a failure count.

After the owner approved the deviations, three gaps were closed. Arrange now has its own cases: it ends either activity at once, and nothing starts until Done. The zoomies half first failed only because the stool was still placed and the room was too full for a loop, so that case moved to where the room is already empty. A `-procedural` mode suffix runs every check on the fallback renderer, and rendered frames confirmed the book, speed lines and dash pose draw there too. The sound-on run first logged only two sounds, which looked like the throttle was blocking everything. It was not: the one poke in the test is a blink, its sound fires after the poke has already ended reading, and the activities have no sounds of their own.

### Zoomies that never ran (review of #107)

Codex's review found that holding the camera at the closest view let zoomies record after the blob had moved about seven units. The loop was planned against the whole floor band, but at a held view `view_step` keeps the blob's own walking inside the frame. Each leg then stalled on its first frame, and the stall rule from the approved deviation (a leg that stops progressing ends early) let the routine land, pant and save as if it had run. The repair has two sides. Completion now depends on the measured dash distance against the same 270-unit minimum the planner already used, and the planner keeps only points the blob can reach from where it stands. The test needed some care. The first Closer tap after earlier cases didn't register, so the case presses until the level is reached. Copying the probe's `room_time` shortcut brought the companion's next offer inside the 13.5 s lead and silently blocked a later check, so the case now runs last. A hand-built "blocked" loop turned out to be runnable inside the held view, so the criterion is tested directly with a deliberately short dash instead.

The preview-capture focus fix from #108 is backported here: the capture window is unfocusable, and `tick` restores the test's focus state if the window loses focus anyway. One of three parallel windowed runs did log a focus loss, at start-up, and passed.

## Room activities, batch 2: tea, snack and knitting (December 11, 2026)

With five routines, one file mixing every phase `match` would have passed a thousand lines, so the owner approved splitting it before adding anything. [`room_activities.gd`](../scripts/room_activities.gd) keeps the shared rules (when to start, the weighted choice, the approach, interruption, the pause) and each routine lives in [`scripts/activities/`](../scripts/activities/). Furniture props became named rests in the layout (`book`, `cup`, `plate`, `yarn`) instead of one hard-coded book. The order of choices was kept so seeded batch-1 runs draw the same numbers: the restructure was proven with the three new routines as placeholders that never start, and every batch-1 mode and all 23 seed runs passed before any new behaviour existed.

The first passing run still printed seven resources in use at exit. Each routine held its controller and the controller held the routines, a reference cycle that `RefCounted` never frees; routines now hold the controller through a `WeakRef`.

Each new routine puts its expression in the body rather than in sound: cheeks puff and the steam bends on each blow, eyes close on each sip; bites squash and stretch and cut notches into the biscuit; the knitting sways in time with the needle ticks and stops when the yarn ball rolls away so the blob can watch it. Effects that outlast a routine (thin steam, landed crumbs, the biscuit fading back) run on their own clock, which ticks even between activities. Landed crumbs are converted into the mat's own space once, so they travel and disappear with the mat.

Windowed preview runs sometimes failed: reading stopped before putting the book back, and nothing could start again. Headless runs never did this. A probe printed when a routine ended unfinished showed every hold clear except `room_visible`, which was false through `Discovery.focused`. Frame capture needs a real window, so it takes part in OS focus. When another window, often a parallel Godot run, took focus, `Blob._notification` correctly left the room unwatched. On focus in, it also turned the actor's `_process` back on behind the test's back. That explains why the failure was intermittent and appeared mostly under parallel load. The capture window is now unfocusable, and `tick` restores the test's state and logs a note if focus is lost anyway. See [plans/room-activities-batch2.md](../plans/room-activities-batch2.md).

## Transitions between room actions (December 12, 2026)

[10a0ae0](https://github.com/miguelxhubgitty/dont-touch-me/commit/10a0ae0) keeps a short memory of the pose the player saw. The worst measured change came when a walk cut a tall stretch short. Sleep already had a useful handoff. Smoothing every frame would have weakened pokes and changed the rhythm of the walk.

The first experiment wrote the blended channels into the model. The renderer parity test caught the changed values, and the tier fixture exposed an obsolete silhouette after a forced reset. The correction lives in the displayed pose, with the same transform for procedural drawing, touch and attachments. Seeks invalidate the outgoing pose. Both tests then passed. The footage also exposed a disappearing yawn on the first step. The mouth now closes through that step. See [measurements and marker ownership](../plans/animation-continuity.md).

## Consolidated Windows playtest (December 11, 2026)

After #107, #108 and #109 merged, [plans/consolidated-playtest.md](../plans/consolidated-playtest.md) became the single walkthrough for one fresh ordinary-route profile. It is ordered so each earned item unlocks the next step: hum, then duet (Side Table), Stretch (Soft Scarf), furniture staging for the five activities, and sleep (Nightcap). `tests/playtest.ps1 -TimeScale` passes Godot's `--time-scale`. Gameplay timing all runs on frame delta, and the save timestamp is the only wall-clock read in `scripts/`, so a faster scale shortens waits without changing rules. Sound is not scaled, so duets and feel are judged at normal speed.

A launch check failed with "Godot resource import failed" and printed no import output. The cause was passing the windowed `Godot_v4.7.2-stable_win64.exe` to `-Godot`. PowerShell does not wait for a GUI-subsystem program or set `$LASTEXITCODE` for it, so the launcher's `$LASTEXITCODE -ne 0` check saw `$null`. The `godot` shim already points to the console build, and launching through it passed. The walkthrough and the launcher's help now name the console build.

## Close view creeping after the blob (December 11, 2026)

#110's CI failed once in relationship first-minutes: "at a close step its own walking … never pans after it: 8 pans, 0.3 px". The same check failed 6 times in 72 runs on `34d5aea` and 2 times in 72 on `22270c8`, before the room activities, so it was #106 behavior and not the activities. A probe printed the held view's state on each counted pan. No activity, offer, layout or step change was involved; only `held_shift.x` moved, by 0.2–0.4 px a frame. `Relationship._update_view` framed a step once, but its `else` branch still ran `_framed_shift` every frame. That function measures the drawn blob through `actor.global_transform`, including the walking hop, lean and squash, while `SpatialMovement.view_step` clamps the feet against a fixed FRAME box. Near an edge, the two disagreed by a fraction of a pixel, and the view followed.

Widening `view_step`'s margin would only shrink the window for the race, and furniture routes and activity approaches are not clamped to the view at all. The owner asked for the chosen view to stay still during autonomous movement, so the fix is at the camera instead. `_player_moves_blob()` limits the per-frame follow to a poke reaction or an approach or contact phase, and never while the blob walks, an activity runs or it retreats. A new check places the blob at the edge of the held view: the old code panned 220 px every run, the fix holds still, and a poke reaction there still reframes it. First-minutes passed 72 of 72 runs. See [plans/close-view-stationary.md](../plans/close-view-stationary.md).

## Audio pass with the purchased libraries (December 12, 2026)

The owner asked for a full audio pass with Cozy SFX Complete and Cozy Music Complete. Main had 35 enabled cues, all on the blob ([plans/audio-pass.md](../plans/audio-pass.md)); every touch used one generated click, and walking, the five activities, petting, furniture, wardrobe, menus, discoveries, ambience and music were silent. The audit and the library inventory are in [audio/COVERAGE.md](../audio/COVERAGE.md).

The repository is public, and both licences forbid redistributing the sounds as assets. So the audio never enters Git. A manifest names the 163 files and each archive's SHA-256, and [`import_licensed_audio.py`](../tools/audio/import_licensed_audio.py) writes them to the gitignored `audio/licensed/`. Every licensed path is optional: CI and fresh clones hear main's sounds, and the tests inject generated tones so the rules are checked either way.

Most of main's audio files were touched by Codex's #113, so the new sound lives in one observer, [`RoomSound`](../scripts/room_sound.gd). It reads state the game already keeps (activity phase and elapsed time, walking hop, relationship phase and stroke distance, idle stage, panel visibility, discovery receipts) and existing signals. The only gameplay-file edit is three lines in `blob.gd._ready()`. Timed beats reuse the routines' own constants (page turns, puffs, sips, stitches), so sound follows any retuning.

Three things failed first. Connecting every button's `pressed` signal broke the privacy-policy suites, which require the hidden desktop button to have no connections; touch menus also activate through `gui_input` and never emit `pressed`. Buttons are now heard from `gui_input` releases. Scenario restarts then leaked 8–16 objects at quit: the test teardown drained only the audio manager's playbacks, so it now also drains the room-sound players. Last, exported builds do not include loose JSON besides `blob_events.json`, so the bank is optional and the layer stays silent in exports until release audio review approves the purchased sounds.

Levels were set by measurement, not by ear. The purchased takes average about −16 dB against main's −24 dB candidates, so the two groups used inside existing cues are imported 8 dB down, and bank levels sit the activity foley below the touch click. Music measured about 6 dB above the effects as a continuous bed, so it was lowered to −30 dB. The owner's listening review decides the final levels.

## 11 December 2026 · Our First Tune review candidate

The first Handbook link could focus a note outside its scroll window. The regression now opens the guide result before any other menu and checks the visible rectangle. [ExpandedHandbook.open_section](../scripts/expanded_handbook.gd) waits for wrapping and final viewport size. [RoomActivities](../scripts/room_activities.gd) respects whether a welcome can appear and distinguishes an interrupted routine from a completed one. Only an interrupted sole option can retry after waking, following the quiet interval.

[Discovery.record](../scripts/discovery.gd) includes the result type in the existing save operation. [RewardReveal](../scripts/reward_reveal.gd) takes focus at a safe point and the actor holds its local clock. Dismissal acknowledges the result separately from the optional wardrobe or room action. The distinction mattered on restart. An unread Zoomies note should leave a quiet reminder while an unseen earned item deserves the foreground.

The first capture had text inside the medallion because wrapped labels were measured before width settled. The landscape log also exposed an invalid star polygon at a subpixel radius. The corrected version sizes text after layout, draws the star around the origin and omits subpixel glints. [Player checks and walkthrough](../plans/our-first-tune.md) cover the [implementation](https://github.com/miguelxhubgitty/dont-touch-me/commit/e6457076819a51147f609c1eebbe5c31291ff589).

## Combined audiovisual candidate (December 12, 2026)

The isolated snapshot preserves the three drafts. [The integration](https://github.com/miguelxhubgitty/dont-touch-me/commit/9047eb3) gives each animated contact one owner. Polling alongside the pose signal would double footsteps. Playing the earned cue on save would make a deferred reveal sound before the player saw it. The visible bloom now determines its timing.

An end count of three hid a snack bug. The test recorded the bite phase for each increment and got 1, 1, 1. The fix allows one midpoint per phase and requires a chew before the next contact. A separate rendered mixer probe checked that the first chew could be interrupted and a later snack completed. The [review record and export plan](../plans/audiovisual-candidate.md) distinguish measured output from speaker listening and explain why a missing JSON bank alone cannot establish package contents.

## 2026-12-16 · Alpha integration and sound selection

Combined #115, #113 and #114 with the focused #116 corrections. Verified tree parity before
release fixes. The old typography patch targeted two intro implementations that now share
one function. Refreshed only the release patch and retained conflict rejection. Restored
the stock art notice in the generator and required its licence in the pack. Added explicit
private staging and a desktop lock requirement. The default export excludes licensed audio.
The [review record](../plans/audiovisual-candidate.md#expansion-and-verification) covers
the Windows playtest and subsequent checks. Original vocals and M4 remain deferred.

## 2026-12-16 · Desktop release startup

A clean process exit hid a limited room with only Settings and Help. The desktop save lock
was missing, so the ordinary player path stayed off. The release check now requires a positive
startup signal with a writable fresh profile and initialized player systems. An isolated copy
without the DLL failed. The complete executable passed, and both desktop packages retained their
matching libraries. Android remained free of the desktop descriptor and binaries.

## 2026-12-16 - Browser player startup

Acquire an exclusive Web Lock before starting Godot so competing tabs never load the save.
The JavaScript bridge needed a global numeric result to recognize the lock. Checked fresh
Blob Store entry, second-tab refusal, room persistence on reopen and audio output.

## 16 December 2026 · Apple packaging (5893c67)

The Mac now uses the same open-file lock as Linux. SaveStore checks for the registered
adapter before reading a Mac Alpha save. The player check includes macOS only through
the desktop path. A missing adapter cannot silently enable unlocked progression.

Godot signs the embedded library again, changing its file hash. The package check
therefore compares both linker IDs and executable sections to the staged build,
verifies the bundle seal and requires full player startup. The Intel fixture
kept its saved value after restart and forced termination and refused a second writer.
The iOS project excludes desktop files. A generic simulator link failed because the
simulator library contained x86_64 only despite its directory name. The Intel simulator
and arm64 device fixture compiled unsigned when targeted separately.

Fast passed 15 suites and 12 scenarios. Python passed 66 with three existing package
or Windows prerequisites skipped. Neither fixture is a full licensed game build.

## 2026-12-16 - Mobile policy link

The iPhone simulator showed Privacy Policy drawn across Settings and Help after entering the
room and after restart. The full mobile player now places the existing button in Settings,
where the container controls its position. Both mobile suites check portrait and landscape
dock separation, visibility and one request per tap. Classic exports retain the standalone link.
