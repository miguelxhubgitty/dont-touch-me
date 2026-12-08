# Sleep-and-wake scenario fixture (proposal)

Status: Proposal awaiting owner design approval. No implementation. Folded into
[gameplay-scenario-runner.md](gameplay-scenario-runner.md) as its first fixture (`sleep_wake`);
if that plan is approved, this file is kept only as the fixture's specification.
Base: origin/main at `f73e65d`.

## Purpose

Add one deterministic test fixture that walks the blob from rest to sleep and back, so the idle
progression and wake-on-touch can be regression-checked without watching the game. It follows the
shared scripted-scenario contract in `agent-skills` (`skills/test-triage/references/scenarios.md`).
Player-visible behavior: none. This is test-only.

## Current behavior (source)

- `scripts/blob.gd`: `_stage_for(idle_time)` returns SLEEPY at 9 s, FALLING_ASLEEP at 12 s and
  ASLEEP at `SLEEP_AFTER` (18 s). Entering ASLEEP sets `asleep` and plays `sleep.enter`.
- `touch_at(point)` accepts a touch inside the visible body, raises `annoyance` and, when `asleep`,
  runs the wake path.
- Existing test tools: `tests/run.ps1 -Suite`, `tests/idle_fixture.gd` (`arm()` finds a seed for an
  eligible idle) and `tests/manual_blob.gd` (manual frame stepping). The fixture reuses these; no
  new runner and no code copied from other projects.

## Pseudocode

```text
suite "sleep_wake" in tests/run.ps1:
    blob = manual_blob with fixed rng and idle_rng seeds
    step frames at 60 fps, recording idle_stage at each change
    assert stages occur in order SETTLING/AWAKE -> SLEEPY (9 s) -> FALLING_ASLEEP (12 s) -> ASLEEP (18 s), each within one frame
    assert asleep becomes true once and sleep.enter is requested once
    touch_at(body centre)
    assert asleep is false, idle_time restarts, annoyance rose, a wake reaction started
    touch_at(background) while asleep (second run)
    assert still asleep and annoyance unchanged
    repeat the whole run with the same seeds; assert identical stage times
```

## Edge cases

- Touch during FALLING_ASLEEP must not set `asleep`.
- A special idle in progress at 18 s finishes before ASLEEP is shown (current code keeps it).
- Audio: assert only the requested event name; no device audio.

## Acceptance

- `pwsh -File tests/run.ps1 -Suite sleep_wake` passes and is part of `fast`.
- Two runs give identical stage times. No release, export, gameplay or audio change.
