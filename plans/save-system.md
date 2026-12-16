# Local save system foundation (proposal)

Status: **Approved by the owner 2026-12-03 (autoload `SaveStore`, JSON, settings kept separate, recovery notices; recover from interruption at every write stage; never overwrite newer saves or sections; keep it simple). Implemented on `claude/save-system-plan` (PR #82), awaiting review.**
Base: `origin/main` at `f487c84`. Workstream 2 of 3; roadmap task T01 (feature F07).
Player-visible behavior in this step: none. The foundation stores nothing new until a feature
(discoveries, unlocks, inventory, customization) registers data with it.

## Current behavior (source)

- The game has no progress save, no autoloads and no shared state service.
- Two preferences already persist, each in its own Godot `ConfigFile`:
  - `scripts/audio_mute_button.gd`: `user://audio_settings.cfg`, key `audio/muted` (default
    `true`), saved on every toggle.
  - `scripts/audio_volume_controls.gd`: `user://audio_volumes.cfg`, keys `volumes/<bus>`
    (0–100, default 100) and `display/orientation` (`Auto`, `Portrait` or `Landscape`), saved
    when a slider gesture ends or an orientation is chosen.
- Both buttons take an overridable `settings_path`, which tests use to stay off real files. All
  suites also run in a per-run temp profile from `tests/run.ps1`.
- Web builds keep `user://` in the browser's IndexedDB; Android and iOS in app storage.

## Design

### What the foundation is

One small script, `scripts/save_store.gd`, registered as the game's first autoload `SaveStore`.
It owns one file, `user://save.json`, and knows nothing about gameplay. Each future feature
registers a **section**: a name, a version, a default value and a validator. The store loads,
validates, migrates and writes sections; features read and update only their own section.

```text
save.json
{
  "format": "dtm-save", "schema": 1,
  "written_at": "<UTC ISO time>", "game_version": "0.1.x",
  "sections": {
    "discoveries": {"version": 1, "data": {...}},   # registered later by T02
    "inventory":   {"version": 1, "data": {...}}    # registered later by T12
  }
}
```

- `schema` changes only if the envelope itself changes. Each section migrates itself
  (`migrate(from_version, data)`), so adding a feature never forces a whole-save migration.
- Unknown sections (for example from a newer game version) are **kept untouched** and written back,
  so a downgrade-then-upgrade never loses data.
- JSON, not `ConfigFile`: `JSON.parse` never constructs engine objects, the file is readable and
  diffable, and validation is explicit. Values are plain strings, numbers, booleans, arrays and
  dictionaries; no resource paths or node references.

### Existing settings stay where they are

The audio and orientation files are **not moved or rewritten** in this step. Their code, paths,
keys and defaults are unchanged, so every player keeps their choices with zero migration risk.
Consolidating them into `save.json` later is possible (a `settings` section that imports the old
files once and keeps them as backups), but only if a future feature needs it, as a separate
approved change.

### Writing safely

```text
write():
    text = JSON.stringify(envelope)
    write text to save.json.tmp
    re-read save.json.tmp and validate it        -> else delete tmp, report "could not save", keep old file
    if migrating for the first time: copy save.json to save.json.pre-schema<N> once (kept)
    rename save.json -> save.json.previous (rolling single backup)
    rename save.json.tmp -> save.json
```

When it writes: after a registered section changes, coalesced (at most once per 0.9 s), plus on
`NOTIFICATION_WM_CLOSE_REQUEST`, `NOTIFICATION_APPLICATION_PAUSED` (mobile background) and
`NOTIFICATION_APPLICATION_FOCUS_OUT`. Nothing is written while no section has changed, so the
current game never creates `save.json`.

### Reading and recovery

```text
load():
    for path in [save.json, save.json.previous]:
        if missing: continue
        envelope = parse and validate
        if invalid: rename to <path>.unreadable[-n] (never overwritten, never deleted); continue
        for each registered section: migrate to current version, validate, else use default and keep
            the original section text under "quarantined" in memory (written back untouched)
        if loaded from .previous: notice = "Restored your previous save."
        return
    start fresh; if anything was set aside: notice = "Your save could not be read. It was kept aside."
    if a file cannot even be moved aside: saving is disabled this session and the player is told
```

The notice uses the existing HUD style in a short, plain message. No data is ever deleted by the
game.

### Tests (all in the per-run temp profile)

New suite `tests/save_store.gd` in the `fast` group:

| Case | Expectation |
|---|---|
| Fresh profile | No file created until a section changes; defaults returned |
| Round trip | Write, new store instance (simulated restart), identical data |
| Migration | Synthetic schema/section v0 fixtures upgrade; `.pre-schema` backup made once |
| Future data | Unknown sections and newer section versions survive a write untouched |
| Corruption | Truncated, non-JSON, wrong types, NaN, huge numbers, wrong `format`: set aside as `.unreadable`, `.previous` restored, notice shown |
| Interrupted write | Leftover `.tmp` ignored and replaced; old save still loads |
| Disk failure | Unwritable path: old file intact, saving disabled with a notice, no crash |
| Settings preserved | `audio_settings.cfg` and `audio_volumes.cfg` byte-identical before and after load and save |
| Restart | Quit and relaunch through the scenario runner (`restart` step) keeps registered data. **Implemented 2026-12-08** as scenarios `save_restart` and `save_recovery` ([runner plan](gameplay-scenario-runner.md#restart-scenarios-2026-12-08)) |

Web and mobile: one manual check per platform at release time that data survives a reload or app
restart (IndexedDB and app sandbox), recorded in `TESTING.md`.

## Edge cases

- Clock changes: `written_at` is informational only; no behavior depends on wall time.
- A session whose save files changed since load or its own last successful write must refuse
  further writes and tell the player to reopen the game. Compare content of the current save,
  previous save and temporary file immediately before writing. Capture a new baseline after
  startup recovery or a successful write. Leave all on-disk files intact on refusal.
- Windows and Linux x86-64 source runs acquire an OS lock on `save.json.lock` before reading or recovering
  the profile. A second process opens without access to the save and refuses progression edits.
  Close the first game and reopen the second to load a fresh snapshot. The empty sidecar stays
  in place. Graceful exit flushes first and releases the handle. Process termination releases it
  through the OS and leaves normal temporary-file recovery available.
- The content guard still checks for changes from older builds and tools that use the same save.
  The adapter stays outside existing exports until desktop packaging has been verified.
  Platform builds without the native adapter retain the previous save behavior. Separate Web
  storage mounts need browser coordination and confirmed IndexedDB persistence before durable
  rewards. Mobile suspend/resume and kill/relaunch need physical-device checks.
- Future discovery rewards must use the stable discovery ID to recognize a completed claim.
  Commit the discovery and any inventory reward in one envelope before publishing the reward.
  After an uncertain write, reload and inspect that same ID before retrying.
- Very large or hostile files: a size cap (proposed 1 MiB) before parsing.

## Acceptance

1. The new suite passes in `fast`; `audio`, `fast` and `android_privacy_policy`/`ios_privacy_policy`
   stay green, proving settings behavior is unchanged.
2. With no feature registered, playing the game creates no `save.json` and changes no existing file.
3. No cloud service, network call, account, analytics or paid API.
4. Export check on a throwaway build: `SaveStore` ships; tests and fixtures do not.

## Dependencies

- Needs nothing to start. The scenario runner (`plans/gameplay-scenario-runner.md`) gains
  `restart` and `save_fixture` steps once this lands.
- First consumers: discoveries/unlocks (T02) and inventory/equipment (`plans/customization.md`).
- The private roadmap lists T00 (architecture audit) before T01. This plan includes the
  save-specific part of that audit; the full T00 audit remains a separate task.

## Open decisions for the owner

1. Autoload `SaveStore` (recommended: future features need it from any scene) versus a node in
   `main.tscn`.
2. JSON file (recommended) versus `ConfigFile` like the existing settings.
3. Leave audio and orientation settings in their current files (recommended) versus consolidating
   now.
4. The recovery notice wording above.

## Implementation record (2026-12-03)

- `scripts/save_store.gd` (autoload `SaveStore` in `project.godot`), `tests/save_store.gd` (74 checks, in `fast`), `tests/run.ps1` (suite registered).
- **Deviations from the pseudocode, for review:**
  1. Load order is `save.json.tmp` (only if complete and valid), then `save.json`, then `.previous`. A temporary file survives only a write that did not finish, so a complete one is always the newest save; this recovers more than the planned order and needs no special case. A half-written temporary file is ignored, never set aside, and replaced by the next write.
  2. A save from a newer game (schema above 1) disables saving for the session with the notice "This save is from a newer version of the game. Progress will not be saved here." A failed write shows "Progress could not be saved." These sit beside the two approved notices and "could not be read or moved" from the plan.
  3. A section that fails validation or migration is kept, untouched, as `<name>.unreadable` inside the save, and the feature restarts from its defaults (rather than locking the feature out of saving).
  4. Values are compared and written back by value. JSON stores numbers as decimals, so preserved sections keep their values exactly, but whole numbers may be rewritten as `9.0`, and integers above 2^53 would lose precision (none exist today).
  5. The `restart` step for the scenario runner (PR #81) follows once both PRs are merged.
- **Evidence (Windows, Godot 4.7.2):** `save_store` 74/74, covering every interruption point of the write (half-written temp file; complete temp file before renames; stop between the two renames, with a valid or damaged temp file), eight kinds of damaged file, repeated damage, newer schema and newer section, unknown sections, migration, invalid sections, write failure and untouched settings files. Mutation checks: removing the newer-save guard fails 3 checks; reverting the load order fails 19. `fast` (9 suites), `audio` (11) and `animation` (22) pass. A throwaway `.pck` export contains `SaveStore` and no tests, runs with no errors, and creates no save file. The notice was rendered once over the real game for a visual check (bottom of the screen, HUD colors, does not block touches). Web and mobile persistence remain manual release checks.

## Review follow-up (2026-12-03)

The owner approved the three revisions above and asked to verify that temporary-file recovery cannot overwrite newer or unsupported-version data. Added:
- If any of `save.json.tmp`, `save.json` or `.previous` was written by a newer game, nothing is loaded and saving stays off for the session, so none of them can be replaced.
- A complete temporary file is used only if it holds every section of `save.json` at the same or a later version. Otherwise `save.json` loads and the temporary file is kept, renamed to `save.json.tmp.unused`, rather than being overwritten by the next write.
- Before renaming anything, a write re-checks `save.json` and `.previous` and refuses to replace a file that became newer after loading (for example, written by another copy of the game).
- Tests: 13 new checks (87 in total), including a mutation check: disabling the section-coverage rule fails the suite.

## Review fixes (2026-12-03)

- **Damaged files beside a loadable one:** the store used to stop at the first readable file. A damaged `save.json` beside a complete temporary file, or a damaged `.previous` beside a good `save.json`, stayed in place, so the next write's rename overwrote the good `.previous` or discarded the damaged copy. Every unreadable `save.json` and `.previous` is now kept aside as `.unreadable` before a file is chosen. Four new checks; they fail on the previous code.
- **Section migration backup:** an upgraded section's original survived only in the rolling `.previous`, lost two writes later. The first write after a section migrates now keeps `save.json.pre-<section>-v<old>` once, never overwritten, as the schema-level `.pre-schema<N>` copy already did. Two new checks.
- **Known limits, not changed:** a failed write disables saving for the rest of the session (simple and safe; the next launch retries). Web (IndexedDB) and mobile persistence remain manual release checks.

## Independent review fixes (2026-12-08)

- **Autoload isolation guard:** `SaveStore._ready()` runs before test scripts' `call_deferred("run")`. `tests/profile_guard.gd`, `tests/scenario_runner.gd`, and `tests/save_store.gd` now check `DTM_TEST_PROFILE` synchronously in `_initialize()` and free `root` children before `quit(1)` so autoloads cannot touch an unisolated `user://`.
- **Temp-file promotion, coverage, and migration backups (`scripts/save_store.gd`):**
  - When `load_save()` selects a complete `save.json.tmp`, it now completes the atomic promotion to `save.json` (moving any valid `save.json` to `.previous` first) immediately so a later truncated `.tmp` cannot leave the recovered save unprotected.
  - `_covers()` now checks `save.json.tmp` against both `save.json` and `save.json.previous` (setting aside a stale `.tmp` as `.tmp.unused`).
  - `_write()` backs up from `_loaded_from` when `save.json` was absent/damaged and `.previous` supplied the migrated save, and removes `.tmp` if backup copying or `save.json -> .previous` rename fails.
  - `parse_file()` validates `is_finite(schema)` and requires finite positive integer section `version` values; `load_save()` resets `notice` and `_notice_timer`.

### macOS player support for Alpha 0.1.2 (approved, implemented in 5893c67)

The full macOS player should keep its progress across launches. Two copies must
never write the same save concurrently. The schema and existing notices stay unchanged.
At 45d53e3, scripts/save_store.gd:79 and scripts/customization/customization.gd:42
exclude macOS. The native descriptor lists Windows and Linux only. The private
release allowlist in release/tools/release.py:558 excludes both Apple targets.

Approved logic:

    Build the existing profile_lock.c for Intel and Apple silicon using the Godot 4.7.2 interface.
    Stage the universal library and descriptor privately for macOS only.
    For an exported macOS Alpha, require the registered native lock before player startup.
    Acquire the save sidecar before reading or recovering data.
    If busy or unavailable, preserve all files and surface the existing save warning.
    Otherwise hold through the session, releasing on close or process exit.
    Reject packages missing the player flag, registration, correct library or licensed audio.
    Keep iOS on its mobile path, with no desktop adapter in the pack.

Acceptance requires native package inspection, working signature seal, DTM_PLAYER_READY
on a clean isolated launch, a persisted change after restart, second-process exclusion,
and reacquisition after normal and interrupted exits. Reject a missing library or
incomplete licensed payload. Check iOS separately and retain Windows/Linux coverage.
Intel execution and Apple silicon execution must be reported separately.

Intel macOS verification used an exported test app with the actual SaveStore.
The second writer was denied, the saved value survived restart and termination,
and a new process reacquired the lock. The source worker also recovered a pending
write and migrated it. Both library slices passed structural checks. Full-game
acceptance with licensed audio and Apple silicon execution remain open.
