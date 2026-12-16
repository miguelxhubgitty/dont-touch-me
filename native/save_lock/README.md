# Native SaveStore profile lock

SaveStore loads this extension for Windows and Linux x86-64 source runs. The checked-in DLL and SO
are built from `profile_lock.c`. Windows uses `LockFileEx` and Linux uses `flock`. Both hold
the lock through an open OS handle. Keep the empty sidecar in place while the profile is in use.
The adapter uses system libraries. The ignored resource directory prevents automatic registration on unsupported platforms.
The [release workflow](../../release/RELEASE_SYSTEM.md#desktop-gameplay-gate) stages the descriptor
separately for desktop builds. Keep the original descriptor and libraries here. Check installed
startup and contention across two copies before shipping.

To rebuild, use Godot 4.7.2 and Zig 0.15.2. From a scratch directory run
`godot --headless --dump-gdextension-interface`, with isolated Godot settings if needed.
From the repository root use the path to that scratch directory in the two build commands.

```text
zig cc -target x86_64-windows-gnu -shared -Os -s -Wall -Wextra -Werror -Wno-cast-function-type-mismatch -I <scratch-directory> -o native/save_lock/profile_lock.dll native/save_lock/profile_lock.c
zig cc -target x86_64-linux-gnu.2.17 -shared -fPIC -Os -s -Wall -Wextra -Werror -Wno-cast-function-type-mismatch -I <scratch-directory> -o native/save_lock/profile_lock.so native/save_lock/profile_lock.c
```

After importing the project, `python -B tests/check_profile_lock.py <Godot executable>` uses a
disposable profile to verify contention, termination, startup recovery and migration.

### macOS

Run `sh native/save_lock/build_macos.sh` on a Mac with Xcode and Godot 4.7.2.
This uses the existing flock implementation and produces a local, ignored universal
dylib. With it present, run `python3 tests/check_profile_lock.py "$(command -v godot)"`.
Source runs without the library keep their previous behavior. A macOS Alpha export
without the registered adapter cannot open or recover the profile. Never include the
built library in a source push. See the release workflow for package validation.
