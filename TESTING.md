# Testing Don't Touch Me

The C3 Wardrobe developer playtest runs from its checkout with
`pwsh -File tests/playtest.ps1 -Feature wardrobe -Orientation portrait`.
Use `-Orientation landscape` for the other layout or `-Fresh` for a separate profile.
The launcher prints the profile and save paths before starting Godot.

For C4 use `pwsh -File tests/playtest.ps1 -Feature combined` from the checkout.
This seeds the stock hat and stool in its isolated debug profile and turns on the
developer annoyance meter. Open **Settings → Wardrobe** or **Settings → Room**.
Use `tests/run.ps1 -Scenario room_placement -Render` for the two orientation captures.

## Development test runner

From the repository root, use PowerShell 7 and Godot 4.7.2 stable. On Windows, point `-Godot` to the console executable so diagnostics reach the terminal. Omit it if `godot` on PATH is the correct executable.

```powershell
pwsh -File tests/run.ps1 fast -Godot <path-to-godot>
pwsh -File tests/run.ps1 audio -Godot <path-to-godot>
pwsh -File tests/run.ps1 animation -Godot <path-to-godot>
pwsh -File tests/run.ps1 full -Godot <path-to-godot> -Python <path-to-python>
```

| Mode | Coverage |
| --- | --- |
| `fast` | Core gameplay, input, tiers, sleep/wake, movement continuity under touches, basic viewport behavior and the local save store. |
| `audio` | Cue dispatch, mute, click streak, fades, voice timing, balancing, variation, preview and saved volumes. |
| `animation` | Authored and procedural playback, pose geometry, interruption, hit outlines, viewport movement, props, speech bubbles and rendered edges. |
| `full` | All three groups plus Godot release and fingerprint checks, existing Python unit tests, and the local typography/Git workflow fixture. |

Run individual suites with `-Suite` instead of a mode. It takes Godot suite names (the `tests/<name>.gd` files listed in the runner), `python` and `workflow`, as an array or a comma-separated string. The project import still runs first. An unknown name stops the run, and a mode cannot be combined with `-Suite`.

```powershell
pwsh -File tests/run.ps1 -Suite behavior -Godot <path-to-godot>
pwsh -File tests/run.ps1 -Suite "audio_mute,manual_landscape" -Godot <path-to-godot>
pwsh -File tests/run.ps1 -Suite python,workflow -Python <path-to-python>
```

Add `-Quiet` to any run to print one `PASS: <check> (<seconds>s)` line per check. If a check fails, the runner prints that check's full output under `--- <check> (FAILED) ---` and stops. Quiet mode only changes what is printed. Failure detection stays the same.

### Gameplay scenarios

Scenarios are short, deterministic gameplay scripts ([plan](plans/gameplay-scenario-runner.md)). Each is a JSON fixture in `tests/scenarios/`, played by `tests/scenario_runner.gd` on the real `main.tscn` with both random generators seeded, 60 Hz manual ticks and genuine viewport touch or mouse input. Scenarios in the `fast` group run with every `fast` and `full` run.

```powershell
pwsh -File tests/run.ps1 -Scenario list                      # ids, groups and descriptions
pwsh -File tests/run.ps1 -Scenario sleep_wake                # one scenario, headless
pwsh -File tests/run.ps1 -Scenario pilot -Repeat 3           # a group, repeated to prove identical traces
pwsh -File tests/run.ps1 -Scenario yawn_interrupt -Render    # also saves PNGs at capture steps (needs a display)
```

Output is one `STEP` line per action and per idle-stage change, then `SCENARIO_PASS` or `SCENARIO_FAILED <step> <reason>`; the exit code matches. Rendered PNGs go to `test-output/scenarios-<timestamp>/`. Headless runs skip captures and say so.

Fixture fields: `id` (the file name), `version` (1), `description`, `groups`, `seeds` (`rng`, `idle_rng`), optional `viewport` and `renderer` (`authored` or `fallback`), and `steps`. Steps are an allowlist: `ticks`, `until` (with `max_ticks`), `poke` (`body_center`, `miss` or `[x, y]`, optional `offset` and `input`), `arm_idle` (forced setup through `tests/idle_fixture.gd`, labelled in the trace), `assert` (`[field, op, value]`), `viewport`, `capture`, `label`, `equip`/`unequip` (customization) and the save steps below. Fields and operators are listed in the runner. A fixture with an unknown step, key, field or out-of-range value fails before any scene loads. To support a new gameplay feature, add a field to `value_of` or a step to the validator and `do_step`; fixtures cannot run arbitrary code or name files.

The audio manager is unmuted under the silent Dummy driver so the `events` field records requested cue names.

Restarts: a fixture with `restart` steps is split into segments, and each segment is a separate Godot process in the same temporary profile, so saved data is checked across a real relaunch rather than a reload in memory. `restart` takes `quit` (the window close request, then a normal exit), `background` (the mobile pause notice, then the process is ended without warning, as a mobile OS may do) or `kill` (ended at once, nothing else runs). Each run starts with no save files. Save steps use a runner-only `scenario_probe` section: `save_probe` (store text values in it), `save_wait` (seconds to wait for the store's own timed write), and `save_fixture` (replace the save files with synthetic ones from `tests/scenarios/saves/<name>/`; it must be followed directly by `restart`). Save fields: `save_probe`, `save_notice`, `save_files` and `saving_enabled`. Inventory steps `own` (item id), `wear` (item id) and `take_off` (slot) go through the `Customization` autoload and are saved, so they are allowed only in restart fixtures; an optional `"expect"` names the result (default `OK`, for example `SAVE_REFUSED`); fields `owned` and `equipped` read its data. The `save` group (`save_restart`, `save_recovery`) also runs in `fast`. Restart scenarios cannot prove Web (IndexedDB) or mobile persistence; those stay manual release checks.
### When to run what

| When | Run |
| --- | --- |
| During development | Only the suites affected by the change, with `-Suite`. |
| Before requesting review | The relevant group (`fast`, `audio` or `animation`) for the area changed. |
| Every code PR | Automated fast checks in GitHub Actions. |
| After an approved merge batch, and before every release | The full suite, once, on the merged result. |

Avoid running the full suite repeatedly during a task. It is the gate for merged batches and releases, not for every edit.

`-Godot` and `-Python` accept a command name or a full path. A command name resolves to the first match on `PATH`, as the shell would, so several installed Pythons are fine; `python` is the default, so on macOS pass `-Python python3`. The runner imports once and stops on nonzero exits, a Godot error, or a timeout. Each Godot invocation has a 270-second limit by default. Use `-TimeoutSeconds` for slower machines. Godot can print shutdown diagnostics despite a zero exit. Suites that play audio end with `await audio_cleanup.finish(self, exit_code)` from `tests/audio_test_cleanup.gd`. It stops the watched audio and waits, with a 2-second failure limit, until Godot has retired every observed playback before quitting. The runner therefore fails on Godot's exit-time leak report (`ObjectDB instances were leaked at exit` or `resources still in use at exit`); rerun the suite with `--verbose` to list the objects. New suites that play audio should attach the helper first in `run()` and finish through it. Treat a normal-game leak or any other runtime error as a blocker.

Godot's Dummy driver is the default. Add `-AudioDriver WASAPI` on Windows for audio suites to use the real Windows driver. Tests still need physical listening checks. Pixel comparisons require a working graphical session with the Compatibility renderer. Always check reported skips and limitations. Full mode also needs Python and Git with the referenced aesthetic history available. To make that ref available, run `git fetch --no-tags origin aesthetic/typography-v1`. Set `DTM_ALPHA_WINDOWS_ZIP` to a known local frozen Alpha ZIP for the optional real-input MSIX regression. The Python suite reports any skipped cases, including unavailable local historical packages or Pillow.

The runner creates a fresh temporary Godot profile for user data and logs (APPDATA, LOCALAPPDATA and XDG_* everywhere, plus HOME on macOS, where `user://` lives under `~/Library/Application Support`). Before the import or any suite, `tests/profile_guard.gd` checks that `user://` resolves inside that profile and stops the whole run if it does not, so no test can read or write a player's real settings or saves. The scenario runner repeats the check before loading a scene. Godot import can regenerate local `.import` or `.uid` metadata, so use a dedicated topic worktree and keep unrelated generated changes out of commits. The typography workflow uses a disposable Git clone under ignored `test-output/`. The runner leaves these files available for diagnosis.

## Continuous integration

`.github/workflows/tests.yml` runs `tests/run.ps1 -Quiet` on Ubuntu with the official Godot 4.7.2 stable Linux build. The workflow downloads Godot once, caches it, and checks it against a pinned SHA-512 from the release's `SHA512-SUMS.txt` on every run.

- **Pull requests:** the `fast` group runs on every code PR. PRs that change only Markdown, `docs/` or `plans/` are skipped.
- **Full suite on a PR:** add the `full-tests` label. The labeled run replaces the fast run rather than adding to it. Other labels do not rerun checks.
- **Manual runs:** use *Actions → Tests → Run workflow* on any branch. Choose a mode (default `full`) or enter a comma-separated `-Suite` list.
- Rendered suites run under a virtual X display (`xvfb-run`) using Mesa's software OpenGL. Headless runs need no display.
- Full mode fetches the full history plus `aesthetic/typography-v1` and creates a local `main` for the workflow fixture.
- On failure, `test-output/` is uploaded as an artifact, without the disposable workflow clone.

CI limitations:

- CI uses only the Dummy audio driver, so it does not cover real audio output.
- Pixel checks run on Mesa's software renderer under Xvfb, not a GPU. A rendered result that passes in CI still needs checking on the target hardware.
- Only Linux is covered. Windows, macOS, Web, Android and iOS behavior, packaging, signing and physical-device checks stay manual.
- Python cases that need the frozen Alpha packages, `DTM_ALPHA_WINDOWS_ZIP` or Pillow skip in CI. Read the reported skips.
- The documentation-only skip relies on GitHub's `paths-ignore`. If this check is ever made required in branch protection, docs-only PRs will wait for a check that never runs, so the trigger must be adjusted first.
- CI does not replace the local strict checks before merging. It applies the same failure rules: nonzero exit, `FAIL:` assertions, Godot errors, exit-time leaks and timeouts.

Run optional contact sheets directly with `godot --path . --script tests/render.gd`. Browser smoke checks require an existing, separately approved Web export and Playwright. Package validation, exports, signing, certification, and publication are separate release work. Physical Android/iOS tests still need to cover touch, simultaneous inputs, safe areas, audio output and latency, focus/background/resume, and device performance. Check browser autoplay and mobile audio on the actual Web target.

## Historical validation — October 29, 2026

## Final free-preparation follow-up

See [release/FINAL_AUDIT.md](release/FINAL_AUDIT.md): privacy/support Pages published and verified; existing APK/AAB audited without rebuilding; all 39 original graphics inspected; 237,076 focused desktop release checks and 179 package checks passed. The existing APK also installed and ran in BlueStacks Pie64 (Android 9) at two display profiles; tap reactions, dialogue, sleep/wake and portrait presentation were observed. Original emulator display/security settings were restored/preserved and the test instance closed. No physical device, newer Android OS, iOS build or production credential was used. The game/source/binary hashes are unchanged.

## Complete publishing-package pass

The latest executed results are in [release/BUILD_REPORT.md](release/BUILD_REPORT.md): all original suites rerun, 179 additional package checks passed (557,525 combined assertions), actual store-sized gameplay renders inspected, final Windows release and signed Android test APK rebuilt, and an unsigned release-mode AAB generated and validated with Google's bundletool. Gameplay code and the 16 reactions are unchanged in this packaging pass. Native mobile tests, production signing, and store submission remain pending.

## Final version 1.0 review

Release candidate for physical-device testing; not a claim of store readiness. Original 16 reactions preserved.

- Fixed a reproduced box hit-test bug: cardboard could be tapped through to the hidden body, and visible peek eyes were not touchable. Drawing and hit testing now share the flap geometry. All three regression assertions pass.
- Final behavior suite: **320,270 checks, 0 failures**. Additional release suite: **237,076 checks, 0 failures** (total **557,346**). The latter dispatches input through real Godot viewports, samples all reactions at four logical phone/tablet aspect ratios, exercises the full 16 × 16 interruption matrix, focus pause/resume, decay/sleep thresholds, and three deterministic mixed-input sessions of 6,000 frames each.
- Windows renderer: reran and visually inspected all 18 intro/reaction/sleep states and four independent logical aspect ratios (720×1280, 720×1600, 960×1280, 720×1920). Dialogue and poses fit the rendered layouts.
- Windows x86-64 release executable generated with embedded game data and application/version resources (`Don't Touch Me`, `1.0.0.0`). Interactive desktop check using computer-use mouse input observed tap responses, rapid input, sliding, hiding, recovery, inactivity sleep, and waking. This was a short desktop session, not a complete manual test of every reaction.
- Final rebuilt Windows executable also completed a 120-frame headless smoke run with exit 0 and no runtime errors. A portable Windows ZIP and local SHA-256 artifact manifest were generated under the ignored `builds/` folder.
- Android debug APK generated directly through the signing-enabled preset with the existing local debug key. Verified v2/v3 signatures, 16 KB ZIP alignment, and all LOAD segment alignments in both shipped ARM64 native libraries. These are static packaging checks, not a 16 KB device execution test.
- APK manifest: expected name/package/version, portrait, minimum SDK 24, target SDK 36, ARM64 only, no requested permissions. APK contains no tests, generated builds, or Markdown documentation. Main/adaptive icons and warm startup background configured; opaque 1024-pixel iOS icon prepared.
- Project import, script loading, export logs, and final automated runs complete without GDScript/runtime errors. Generated output and signing materials are excluded from Git.

Still untested: Android installation/play, mobile frame rate/memory/thermal behavior, device safe areas, iOS build/signing/install, release AAB, and store validation. See `RELEASE_CHECKLIST.md` for the exact remaining steps. No release credentials or device results were invented.

## Initial implementation checks (historical)

Engine: `4.7.2.stable.official.ed1daf0bf`, Windows, OpenGL Compatibility renderer on NVIDIA GeForce RTX 3080.

- Headless editor import and GDScript loading: passed, exit 0. The editor reported missing Android SDK build-tools; no project or script errors remained.
- Automated behavior suite: **320,266 checks, 0 failures**, exit 0. Includes all 16 reactions, tier boundaries and random coverage, repetition exclusion, animation completion, silhouette hitboxes, pose visibility at center and movement edges, tap spam, escape completion, relaxation, sleep/wake, mouse/touch handler paths, release rejection, and portrait/tablet resizing.
- Actual main scene: ran 180 frames using the Windows OpenGL renderer and exited 0 without errors.
- Rendered 18 states (intro, 15 normal reactions, wake, sleep) using the actual Windows renderer. Generated and visually inspected the contact sheet; speech, sign, box, eyes, squash/stretch, jump and offscreen peek rendered correctly.
- Git whitespace validation: passed before commit.

Not tested: manual desktop playthrough, physical touchscreen interaction, Android APK export/install, or iOS export. Automated input tests exercise the same game handlers but do not establish physical device usability. Android requires local SDK/JDK/templates and a signed debug build for installation. iOS export requires macOS/Xcode and signing configuration.

No known gameplay or GDScript errors remain from these checks.

## Android toolchain follow-up — 2026-10-29

Installed and configured on the development PC: Temurin OpenJDK 17, Android command-line tools, Platform-Tools, SDK Platform and Build-Tools 35 and 36, NDK r28b, CMake 3.10.2, and Godot 4.7.2 stable export templates. Java, command-line tools, and template archives were verified against official SHA-256 checksums. The installed Godot template targets Android SDK 36, so matching SDK 36 packages were added beyond the versions listed by the online setup guide.

The first Android export identified a required project setting: `rendering/textures/vram_compression/import_etc2_astc`. Enabled it and successfully exported an ARM64 Android debug APK. Package metadata confirms the correct application name and ID, version 1.0.0, minimum SDK 24, target SDK 36, and no requested permissions. A standard local debug key is used for the installable test copy; signing credentials and APKs remain outside Git. Physical Android installation/play and iOS export remain untested.
