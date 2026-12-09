# Deterministic gameplay scenario runner (proposal)

Status: **Approved by the owner 2026-12-03 (runner, three pilot scenarios, 60 Hz; full isolation on macOS and Windows; reusable for future features). Implemented on `claude/scenario-runner-plan` (PR #81), awaiting review.**
Base: `origin/main` at `f487c84`. Workstream 1 of 3 (with `plans/save-system.md` and
`plans/customization.md`). Player-visible behavior: none; test-only.

This plan turns the private planning study (Reproducible Gameplay States and Credit-Efficient AI
Playtesting) into a concrete test tool. It follows the shared scenario contract in `agent-skills`
(`skills/test-triage/references/scenarios.md`) and absorbs `plans/sleep-wake-fixture.md` (PR #80)
as its first fixture, so there is one runner rather than two.

## Why

Agents currently confirm gameplay by writing a one-off test, or by watching the game with
computer control. Computer control is slow, needs screenshots, uses the most AI credit and cannot be
replayed exactly. Most behavior questions (did the blob fall asleep at 18 s? did a poke during a
yawn interrupt it?) can be answered by a deterministic script in one command, with text output and
images only when asked for.

## Current behavior and reusable seams (source)

| Seam | Source | Use |
|---|---|---|
| Manual time | `blob.gd` `advance(delta)`; `tests/manual_blob.gd` makes `_process` a no-op, so focus-in cannot advance time | Fixed 60 Hz ticks |
| Randomness | `blob.gd` `rng` (randomized in `_ready`) and `idle_rng` | Seed both after `_ready`, then re-schedule idles explicitly |
| Real input | `_unhandled_input` → `_handle_player_touch` → `touch_at`; tests push `InputEventMouseButton`/`InputEventScreenTouch` through a `SubViewport` (`tests/release.gd`, `tests/behavior.gd`) | Pokes and HUD presses use genuine events, never `begin_reaction` |
| Forced setup | `tests/idle_fixture.gd` `IdleFixture.arm(actor, clip, at)` | Reach a specific special idle; labelled as forced in evidence |
| Rendering | `tests/render.gd`, `tests/animation_sleep_eye_render.gd`: `RenderingServer.frame_post_draw`, `get_image()`, PNG under ignored `test-output/` | Capture named checkpoints only |
| Isolation | `tests/run.ps1` points APPDATA, LOCALAPPDATA and XDG_* at a per-run GUID temp profile | Reused; plus an explicit `user://` check (below) |
| Settings files | `audio_mute_button.gd` (`user://audio_settings.cfg`), `audio_volume_controls.gd` (`user://audio_volumes.cfg`) | Must only ever be touched inside the temp profile |

Gap found in the audit: on macOS, Godot's `user://` lives under `~/Library/Application Support`,
which the APPDATA/XDG overrides do not move. The runner therefore checks the resolved path itself
and refuses to run if it is outside the temp profile (see Safety).

## Design

One runner script, `tests/scenario_runner.gd`, started through `tests/run.ps1` so it shares the
existing profile, import-once, timeout and strict error/leak handling. Fixtures are small JSON files
in `tests/scenarios/`. `tests/` is already excluded from every export preset.

```powershell
pwsh -File tests/run.ps1 -Scenario list
pwsh -File tests/run.ps1 -Scenario sleep_wake
pwsh -File tests/run.ps1 -Scenario sleep_wake,yawn_interrupt -Render   # PNGs at capture steps
pwsh -File tests/run.ps1 -Scenario pilot -Repeat 3                    # determinism proof
```

Fixture shape (version 1):

```json
{
  "id": "yawn_interrupt", "version": 1,
  "seeds": {"rng": 9, "idle_rng": 9},
  "viewport": [720, 1280], "renderer": "authored",
  "steps": [
    {"arm_idle": "YAWN", "at": 0.9},
    {"ticks": 30},
    {"poke": "body_center"},
    {"ticks": 6},
    {"assert": {"reaction_active": true, "special_idle": "NONE"}},
    {"capture": "after_poke"}
  ]
}
```

Allowed steps (an allowlist; anything else fails validation before Godot loads the scene):
`ticks`, `until` (bounded wait for a named state such as `stage: ASLEEP`, with a tick limit),
`poke` (`body_center`, `body_offset [dx,dy]`, `point [x,y]`, `miss`), `hud` (press a named HUD
button), `viewport` (resize), `arm_idle` (forced, labelled), `assert` (named fields, `==`, `<`,
`>`, `in`), `capture` (render mode only), and later `restart` and `save_fixture` once the save
system exists. There is no expression evaluation, no arbitrary method call and no file path input.

Recorded fields: tick, time, idle_time, idle stage, special idle, asleep, annoyance, tier, streak,
reaction and elapsed, body position and scale, movement state, requested audio event names (Dummy
driver), and, in render mode, the capture file names.

### Pseudocode

```text
run.ps1 -Scenario ids:
    create temp profile (existing), import once (existing)
    godot --headless|rendered --script tests/scenario_runner.gd -- --scenarios=ids [--render] [--repeat=n]

scenario_runner:
    for each id: load JSON, validate against the allowlist and bounds -> else SCENARIO_FAILED setup
    assert OS.get_user_data_dir() is inside the temp profile -> else fail before any scene loads
    for each run in 1..repeat:
        scene = instantiate main.tscn; swap root script to manual_blob (restore scene flags as tests do)
        add to SubViewport sized to fixture viewport; await ready
        seed rng and idle_rng from fixture; reset idle schedule deterministically
        print SCENARIO_START id version seeds godot commit renderer mode
        for step in steps (tick counter starts at 0, inputs applied before advance on the same tick):
            apply step; actor.advance(1/60) per tick
            print one line per step with the recorded fields
            on capture: wait frame_post_draw without advancing the actor, save PNG
        drain audio (existing cleanup), free scene
    compare traces across repeats (excluding wall time and file paths)
    print SCENARIO_PASS or SCENARIO_FAILED step reason; exit code matches
```

## First fixtures (pilot)

| ID | Proves |
|---|---|
| `sleep_wake` | Stages SETTLING/AWAKE → SLEEPY (9 s) → FALLING_ASLEEP (12 s) → ASLEEP (18 s) each within one tick; `sleep.enter` once; a real poke wakes; a miss while asleep does not (from `plans/sleep-wake-fixture.md`) |
| `annoyance_streak` | Streak multipliers, the 1.8 s reset and decay boundaries; a miss is not a successful poke; annoyance stays within 0–100 |
| `yawn_interrupt` | A poke during Yawn interrupts it and starts a reaction; a miss follows the existing rules |

The remaining catalogue (awake idle, annoyance tiers, Stretch/Humming interrupts, Sleep Twitch,
protected motion, HUD and resize) follows in small batches once the pilot is approved.

## Safety

- Fails closed if the resolved `user://` path is not inside the run's temp profile, before any
  scene, settings or save code runs. A self-test proves an unsafe profile is refused.
- Never reads, writes or deletes the player's real settings or save files. Save fixtures (later)
  are synthetic files written into the temp profile only.
- No runtime debug menu, server, network, MCP or game-code change. Rendered runs use the game's
  own renderer, never desktop screenshots or OS mouse input.

## Credit policy

One batched command per question; text trace first; images only at requested capture steps
(normally none headless, one to three rendered). Zero computer-use calls for anything a scenario
can establish. Measured per run: command count, wall time, images produced. Computer control stays
for what scripts cannot show: real touch feel, device audio, focus behavior and fun.

## Acceptance

1. `pwsh -File tests/run.ps1 -Scenario pilot -Repeat 3` passes; all three traces are identical; a
   different seed changes eligible random choices without breaking any assertion.
2. Each pilot fixture fails first against a deliberately wrong expectation, then passes (proof the
   assertions can fail).
3. Headless and rendered traces match for the same fixture; rendered PNGs show the real game at the
   expected pose, in both the authored and fallback renderers where applicable.
4. Invalid fixtures (unknown step, bad bounds, unsafe path) fail with a clear setup error and exit
   code. The unsafe-profile self-test fails before scene creation.
5. Existing groups unchanged and passing: `fast`, plus `animation` for the render path. Pilot runs
   inside `fast` in headless mode. No change to gameplay, audio, art or exports.
6. `dtm-dev` gets a short pointer to the command in a separate `agent-skills` PR after this merges.

## Dependencies

- None to start. `plans/save-system.md` adds `restart` and `save_fixture` steps once its API exists.
  `plans/customization.md` uses rendered captures to check attachments across every reaction.
- Supersedes `plans/sleep-wake-fixture.md` on approval (that file is updated to point here).

## Open decisions for the owner

1. Approve the runner shape (one runner inside `run.ps1`, JSON fixtures) versus one GDScript suite
   per scenario.
2. Approve the three pilot fixtures.
3. Fixture tick rate 60 Hz (recommended), or 90 Hz to match the multiples-of-nine preference. 60 Hz
   matches the existing manual-step tests, so it is the default unless you prefer otherwise.

## Implementation record (2026-12-03)

- `tests/scenario_runner.gd`, `tests/profile_guard.gd`, `tests/scenarios/{sleep_wake,annoyance_streak,yawn_interrupt}.json`, `tests/run.ps1` (`-Scenario`, `-Render`, `-Repeat`, scenario groups, profile guard, HOME on macOS) and `TESTING.md`.
- **Deviations from the pseudocode (minor, recorded for review):** the `hud` step is not implemented yet (HUD isolation stays covered by the existing `manual_landscape` and privacy-policy suites; add the step when a scenario needs it). `restart` and `save_fixture` wait for the save system, as planned. The profile check also runs once for every `run.ps1` invocation (`tests/profile_guard.gd`), not only for scenarios.
- **Findings recorded by the fixtures:** the AWAKE stage starts at tick 181, not 180, because 180 additions of 1/60 s land just under 3.0 s (existing behavior, now asserted as within one tick). Annoyance holds through the 3 s grace period and then follows 0.45 × (idle − 3)², matching `CURRENT_STATE.md`.
- **Evidence (Windows, Godot 4.7.2):** `-Scenario pilot -Repeat 3` passes with identical traces; headless and rendered traces match line for line (90 lines); all three pass on the fallback renderer and with different seeds (which change the chosen idles); wrong expectations failed before being corrected; an invalid fixture and a mismatched or missing profile are refused before any scene loads, writing nothing; `fast` (8 suites + 3 scenarios) and `workflow` pass. **macOS verified 2026-12-03** (Intel Mac, Godot 4.7.2, by the Mac Claude session at `5d87c27`): pilot `-Repeat 3` passed twice with identical traces; the guard refused a mismatched HOME/profile with exit 1 and wrote nothing to the profile; the real `~/Library/Application Support/Godot/app_userdata/Don't Touch Me` (38 entries) was unchanged by path, size and modification time. Owner approved the runner and all three pilot scenarios the same day.

## Restart scenarios (2026-12-08)

C3 Wardrobe fixtures extend this flow with `settings` navigation and `wardrobe_tap` on
`[slot, item_id]`. An empty item ID taps None. The runner hits the centers of the live
controls with press and release events. `wardrobe_wear` checks wear and removal over
relaunches, and `wardrobe_newer_save` checks Settings with unreadable newer saves.

Status: **implemented on `claude/restart-scenario`, in review.** Requested by the owner on 2026-12-08 after #81–#83 merged; it fulfils the `restart` and `save_fixture` steps this plan and `plans/save-system.md` (Tests: "Restart") already listed. Test-only; no game code changed.

Player-visible behavior: none.

### Design

A relaunch is only honest if it is a new process: the autoload `SaveStore` loads `user://save.json` once, in its `_ready()`, at game start. So a fixture with `restart` steps is split into **segments**, and every segment runs as its own Godot process (same engine, project, display mode and isolated profile). The parent runner process plays nothing itself for such a fixture; it launches the segments in order and checks how each ended.

| Step | Meaning |
|---|---|
| `restart: quit` | Every node gets the window close request, then the process exits normally (the desktop quit path) |
| `restart: background` | Every node gets `NOTIFICATION_APPLICATION_PAUSED`, then the process is ended without further notice (a mobile OS ending a backgrounded app) |
| `restart: kill` | The process is ended at once; nothing else runs (crash or forced stop) |
| `save_probe: {..}` | Stores text values in a runner-only section, `scenario_probe` (v1, registered on every launch like a feature would) |
| `save_wait: n` | Waits up to n real seconds for the store's own timed write (game time does not move) |
| `save_fixture: name` | Replaces the profile's save files with synthetic files from `tests/scenarios/saves/<name>/` (`save.json`, `.tmp`, `.previous` only); the current process is stopped from writing over them, and the step must be followed directly by `restart` |

New fields: `save_probe`, `save_notice`, `save_files` (sorted `save.json*` names in `user://`) and `saving_enabled`. Fixtures still cannot name other sections, paths or code.

```text
parent, fixture with restart steps, each repeat:
    delete save.json* in user://   (profile already proven isolated)
    for segment k in 0..restarts:
        exit = run godot [--headless] --script scenario_runner.gd -- --scenarios=id --segment=k
        reprint its output (run.ps1 still fails on FAIL, ERROR and leak lines); keep its STEP lines for -Repeat
        last segment: needs SCENARIO_PASS and exit 0
        other segments: need SCENARIO_RESTART; mode quit also needs exit 0
child, segment k:
    profile check (unchanged); load main.tscn as today; register scenario_probe
    play the steps after restart k-1 up to and including restart k (step numbers stay the fixture's)
    at restart: print SCENARIO_RESTART id segment step mode, free the scene, then
        quit       -> propagate WM_CLOSE_REQUEST; normal finish (exit 0)
        background -> propagate APPLICATION_PAUSED; OS.kill(self)
        kill       -> OS.kill(self)
```

Fixtures (group `save`, also in `fast`):

| ID | Proves |
|---|---|
| `save_restart` | A change survives quit before the timed write; the timed write happens; a change made just before backgrounding survives; a change made just before a forced stop is lost while the last written data is intact and loads with no notice; the relaunched game still responds to a poke |
| `save_recovery` | A complete leftover `.tmp` loads and is promoted (`.previous` kept); a damaged `save.json` is kept as `.unreadable`, `.previous` restores with the restored notice, and the next write works; a save from a newer game is neither loaded nor written over across two relaunches |

### Evidence (Windows, Godot 4.7.2, 2026-12-08)

- `-Scenario save` passes (10 relaunches: 6 + 4 processes); `-Scenario save -Repeat 3` reports both deterministic; `-Scenario save_restart,hat_wake -Render` passes; `fast` passes (9 suites + 5 scenarios; restarts add about 3 s).
- Mutation checks, each reverted: removing the pause flush from `SaveStore._notification` fails `save_restart` step 12; removing the close-request and exit flushes fails step 5; expecting a forced stop to keep unsaved data fails step 16.
- Invalid fixtures (`save_fixture` not followed by `restart`; unknown restart mode) are refused before any scene loads.
- Not covered: Web (IndexedDB) and Android/iOS persistence remain manual release checks; macOS has not run these two scenarios yet (the profile guard and HOME isolation they rely on were verified there on 2026-12-03).
