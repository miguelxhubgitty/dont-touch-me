"""Run the SaveStore lease and crash-recovery test with separate Godot processes."""

import argparse
import json
import os
from pathlib import Path
from queue import Empty, Queue
import subprocess
import sys
import tempfile
from threading import Thread
import time


ROOT = Path(__file__).resolve().parents[1]


def check_profile_lock(godot, profile):
    # Spaces and non-ASCII characters also exercise the native path conversions.
    profile.mkdir()
    env = {
        **os.environ,
        **dict.fromkeys(("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
                         "DTM_TEST_PROFILE"), str(profile)),
    }
    if sys.platform == "darwin":
        env["HOME"] = str(profile)
    args = [godot, "--headless", "--max-fps", "30", "--audio-driver", "Dummy", "--path", str(ROOT),
            "--script", "res://tests/profile_lock_worker.gd", "--"]

    def run(mode):
        child = subprocess.run(args + [mode], env=env, stdin=subprocess.DEVNULL,
                               capture_output=True, text=True, timeout=15)
        if child.returncode or child.stderr:
            raise AssertionError(f"{mode} failed ({child.returncode})\n{child.stdout}\n{child.stderr}")

    with subprocess.Popen(args + ["hold"], env=env, stdin=subprocess.DEVNULL, text=True,
                          encoding="utf-8", errors="replace", stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT) as owner:
        lines = Queue()
        def read_output():
            for line in owner.stdout:
                lines.put(line)

        reader = Thread(target=read_output, daemon=True)
        reader.start()
        try:
            deadline = time.monotonic() + 15
            output = []
            while True:
                try:
                    line = lines.get(timeout=max(0, deadline - time.monotonic()))
                except Empty as exc:
                    raise AssertionError("The first Godot process never took the lock.\n" + "".join(output)) from exc
                output.append(line)
                if line.startswith("PROFILE_LOCK_READY "):
                    break
            user_dir = Path(line.removeprefix("PROFILE_LOCK_READY ").strip()).resolve()
            assert user_dir.is_relative_to(profile.resolve())
            save = user_dir / "save.json"
            interrupted = user_dir / "save.json.tmp"
            lock = user_dir / "save.json.lock"
            assert lock.is_file(), "Godot failed to create the native lock sidecar"
            old = json.dumps({"format": "dtm-save", "schema": 1,
                              "sections": {"lock_test": {"version": 1, "data": {"count": 3}}}})
            pending = old.replace('"count": 3', '"count": 9')
            save.write_text(old, encoding="utf-8")
            interrupted.write_text(pending, encoding="utf-8")
            run("contend")
            assert save.read_text(encoding="utf-8") == old
            assert interrupted.read_text(encoding="utf-8") == pending
            assert not (user_dir / "save.json.previous").exists()
        finally:
            if owner.poll() is None:
                owner.kill()
            owner.wait(timeout=10)
            reader.join(timeout=5)

    # The sidecar survives termination. The kernel has released the lease, so the next
    # Godot process can promote .tmp and write its normal pre-migration backup.
    run("recover")
    assert lock.is_file() and not interrupted.exists()
    assert json.loads(save.read_text(encoding="utf-8"))["sections"]["lock_test"] == {
        "version": 2, "data": {"count": 10},
    }
    assert (user_dir / "save.json.pre-lock_test-v1").read_text(encoding="utf-8") == pending
    print("PASS: Godot contention, termination, temporary recovery and migration")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", help="Path to the Godot executable")
    arguments = parser.parse_args()
    output_dir = ROOT / "test-output"
    output_dir.mkdir(exist_ok=True)
    (output_dir / ".gdignore").touch(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="lock-", dir=output_dir) as directory:
        check_profile_lock(arguments.godot, Path(directory) / "Perfil São")
