# Local multi-platform release system

## Explicit GitHub release publication

The optional [GitHub Releases adapter](GITHUB_RELEASES.md) publishes existing distributable packages after one explicit owner release approval, with immutable tag/asset checks, resumable uploads and anonymous checksum verification. Ordinary prepare/export/tag pushes do not publish. Verified publication records supersede the initial unpublished baseline.

The core system prepares free Public Alpha artifacts locally; only the separately approved GitHub adapter publishes. It creates no account, payment or signing identity. Follow `../BRANCH_WORKFLOW.md` first: current gameplay from main, a fresh `release/v<version>` branch and the reviewed aesthetic patch. Never merge release presentation into main.

## Desktop gameplay gate

For 0.2.0 keep public presets in Git. Run sync with the private flag unset. The release branch includes
the save adapter descriptor and UID. Verify the descriptor against the ignored native source folder.
Set `DTM_PRIVATE_ALPHA=1` for validation, export and packaging. The exporter stages target filters
temporarily, checks the packaged resources and restores the exact tracked configuration on exit.

Use `python rivalry/stage_sfx.py <approved-Cozy-SFX-archive>` in isolated staging. Copy only the 43
verified takes to ignored `duel_audio/`. Compare with `release/duel-audio.json`. On Windows a project
volume junction requires `DTM_DUEL_AUDIO_ROOT` to match the verified physical directory. All 21 actions
use purchased effects on native platforms. Web keeps the public effects. Omit the companion room bank,
music and source archives. Keep Spaceyyy credited in the notices.

When using a separate production volume, set `DTM_RENDER_ROOT` to a dedicated store artwork directory
on that volume. Check each game capture and stage only the catalog files in Git.
Never push private staging files. Non-desktop packs exclude the adapter. For a private Web export, include web in the target list and run
`web-test` before uploading. Require a secure browser context and Web Locks. A competing tab
must wait for the owner tab to close and then reload.

For Windows and Linux, export checks the player feature, extension registration and matching library.
Keep the DLL or SO beside the executable. On a matching host, a 120-frame smoke run must report
`DTM_PLAYER_READY`, `DTM_DUEL_READY` and `DTM_DUEL_AUDIO_READY 21` from a fresh isolated profile.
A cross-built Linux package still needs a Linux launch before distribution. To repeat this gate
on Linux, extract the ZIP and use a fresh temporary XDG_DATA_HOME, XDG_CONFIG_HOME and XDG_CACHE_HOME
with `./DontTouchMe.x86_64 --headless --quit-after 120 -- --verify-player`. Check the marker and
reject script or engine errors. This diagnostic never unlocks features or grants inventory.

## Canonical editable information

For the immutable runtime source and per-version build, submission and publication outcomes, use the [versioned release manifests](distribution/RELEASE_MANIFESTS.md).

- `catalog/game.json`: version/build numbers, publisher, free/no-payments policy, descriptions, asset references, content/rating information, privacy/support, notices and branding. Keep the current legal name until an approved rename. Ratings and developer-account verification are not claimed complete.
- `catalog/RELEASE_NOTES.md`: player-facing notes.
- `distribution/platforms.json`: 25 destinations, official submission/portal URLs, accepted formats, references to shared material, platform-only overrides, prerequisites, publication status/live URL and last successfully published version. Unknown console details remain explicitly unverified.
- `assets/`: shared real-game screenshots and icon/feature files, generated once near finalization. `catalog/branding/` supplies the 315:250 itch cover. Apple-sized images are reference renders, not native iOS captures.
- Existing `listing.json` and `STORE_LISTING.md` are generated compatibility views. Edit the catalog, then run `sync`, rather than hand-editing multiple listings.

Python 3.10+ standard library and Godot 4.7.2 are required. Commands below run from the game repository root. Replace `python`/`godot` with installed executable paths or set `GODOT`. No runtime or pipeline dependencies need downloading. Optional Web smoke testing uses an already installed Node, Playwright and Chromium-based browser (`NODE_PATH` or `PLAYWRIGHT_MODULE_PATH` can identify the installed module; `BROWSER_EXECUTABLE` can select a browser).

When native discovery is insufficient, resolve the workstation's `browser` or `makeappx` executable
override and pass it as `BROWSER_EXECUTABLE` or `--makeappx` for the command. Build and release assets
continue to resolve relative to the checkout and release catalog.

```powershell
# Dedicated release checkout with verified licensed inputs and public tracked presets.
python release/tools/release.py sync
$env:DTM_PRIVATE_ALPHA = '1'
python release/tools/release.py doctor --godot <godot-executable>
# After text/gameplay freeze: reuse cached phrases and capture the final artwork once.
python release/tools/release.py finalize-assets --godot <godot-executable>
python -m unittest discover -s tests -p test_distribution.py
# Review and commit source, configuration and finalized shared assets before export.
python release/tools/release.py prepare --targets windows linux android-aab web --godot <godot-executable>
python release/tools/release.py web-test --godot <godot-executable>
python release/tools/release.py report
python release/tools/release.py verify
```

`prepare` validates gameplay/layout/typography, source-to-capture fingerprints, metadata and saved assets, then attempts each available export, packages it and writes all platform checklists. `--targets windows web android-apk android-aab linux macos ios` can restrict export attempts. Individual `validate`, `export`, `package` and `report` commands support resuming a partial run. Unavailable targets are recorded; exporter failures return a nonzero exit code and retain logs. A produced file alone never establishes a successful export.

`finalize-assets` reuses the saved finalization receipt when inputs match. It does not regenerate Ink Free phrases; follow the [release typography standard](../BRANCH_WORKFLOW.md#release-typography-standard) after gameplay and dialogue freeze. Update the authoring list when wording changes, reuse compliant cached phrase images, and use `generate_typography.gd -- --finalize-release` for required renders. Import and verify actual 4K fullscreen sharpness before captures and export. Original inventories are archived; do not refresh hashes to conceal stale screenshots.

`export` requires a clean source tree and current validation. Cache receipts combine runtime/config, engine executable and export-template fingerprints and verify output bytes before reuse. Shared metadata changes can require new validation/packaging without another engine export. Package checksums are verified before reusing ZIPs. Changed/corrupt artifacts are never treated as reusable successes. No platform-specific duplicate engine exports are performed.

## Output structure

Everything large/generated stays ignored under `builds/v<version>/`:

```text
windows/   web/   android/   linux/   macos/   ios/
shared/                 one curated metadata/art/notice handoff
checklists/<platform>.md
logs/                   per-stage logs and optional browser evidence
manifest.json           build source commits, checks, signing, raw/package hashes
prerequisites.json      available targets and missing tools/credentials
validation.json         validated source/shared-material fingerprints
REPORT.md               human-readable local readiness
SHA256SUMS              checksums for the complete local handoff
```

**Microsoft Store MSIX adapter (Windows PC only):** After finishing the Windows ZIP with `prepare`, run `python release/tools/build_msix.py` on Windows (SDK MakeAppx + Pillow, plus exact MSIX Partner Center identity). It verifies and reuses the **same Windows ZIP and SHA-256**, creates Store tile sizes from the **approved** release icon, and emits `builds/v<version>/microsoft/*.msix` and an unsigned-build receipt. See [MSIX.md](MSIX.md). No game export, visual authoring, package signing, automatic submission or branch merge occurs. Windows Store packaged desktop MSIX is not Xbox/GDK MSIXVC.

Each format directory has `raw-<target>/` and, where needed, one portable ZIP. The Web ZIP contains `index.html` at its root. Linux ZIP preserves executable bits; macOS ZIP preserves the `.app` structure/modes and adds license notices. Android APK/AAB are already upload-container formats and are not wrapped again. Every destination references the same compatible artifact; a Steam depot or Microsoft Store adapter is not a reason to export the game again.

## Honest target boundaries

- Windows: unsigned x86_64 release, automated exported-executable smoke test.
- Web: single-thread Compatibility export; requires HTTP(S), WebAssembly and WebGL2. Local automated browser smoke is separate from structural export validation. No hosting or DNS is configured.
- Android APK: debug-signed testing build only. The default/debug key is not a production identity.
- Android AAB: release-mode **unsigned** preparation bundle; not Play-upload ready. Requires owner-controlled upload signing and platform verification. No production key is generated or read.
- Linux: cross-exported x86_64 ELF; native execution remains unverified on this Windows host.
- macOS: universal ZIP with an ad hoc seal. See Apple preparation below. Developer ID signing and notarization are separate.
- iOS: local Xcode project only. Follow `IOS_EXPORT.md` for native validation and separate signing gates.
- Store SDKs, GDK/MSIXVC, SteamPipe, portal integrations, native Apple screenshots, ratings/account checks and store approvals remain platform prerequisites, not invented completed work. F-Droid is blocked by the current absence of an original-code/art FOSS license. Amazon's generic Android-phone store closed; its record covers Fire devices.

All registry entries stay `not_published`, with null live URL and published-version fields. Only after separately authorized actual publication should the owner update those fields using verified URLs/version/date. A source push or local package never changes publication state automatically. Keep this release free: no payments, donations, purchases, advertising SDKs or currency integration.

Tag only the finished, verified release commit. Do not move an existing tag or force-push. Committing/pushing this branch or an annotated source tag does not authorize a GitHub Release, binary upload, website deployment or store submission.

## Apple preparation for the full Alpha

Use a private release checkout with the reviewed presentation layer, the released
bundle identifier, a new catalog version and verified licensed inputs. Keep
`DTM_PRIVATE_ALPHA=1` from validation through packaging. Before validation on the Mac run
`sh native/save_lock/build_macos.sh`. Keep the dylib ignored. Rebuild after a C
or engine change. The release fingerprint includes the local dylib.

Set catalog `native_version` to the numeric release, `macos_build_version` to the
new Mac build and `ios_build_version` to a fresh positive integer above the last
uploaded build (3). Supply the organization identifier locally as `DTM_IOS_TEAM_ID`.
After checking the pinned source and validating it, run
`python3 release/tools/release.py export --targets macos ios`.
Check both target statuses before packaging. Never distribute the raw output tree.

- macOS checks the resource pack, signature, both lock architectures, linker IDs,
  executable code and full-player startup using a temporary HOME. Also exercise two
  installed copies, restart and crash recovery before shipping.
- iOS uses a temporary copy without the desktop adapter, checks the pack, applies
  the existing orientation fix and checks Xcode settings. Preserve any prior raw-ios
  project outside the output tree before regenerating it. Open the generated
  DontTouchMe.xcodeproj privately. Compile unsigned with CODE_SIGNING_ALLOWED=NO.
  Match simulator ARCHS to the actual simulator libgodot.a slices. Keep devices arm64.
  No IPA, signing, upload or store action is performed by this export.
