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
