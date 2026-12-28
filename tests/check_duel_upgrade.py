"""Launch the default entry twice. Keep companion bytes and both duel generations intact."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def snapshot(folder):
    return {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
            for p in folder.iterdir() if p.is_file() and not p.name.endswith(".lock")}


def launch(engine, env, dimensions):
    result = subprocess.run([engine, "--headless", "--path", str(ROOT), "--resolution", dimensions,
                             "--quit-after", "60", "--", "--verify-player"],
                            env=env, text=True, errors="replace", capture_output=True, timeout=60)
    log = result.stdout + result.stderr
    if result.returncode or "ERROR:" in log or "DTM_DUEL_READY" not in log.splitlines():
        raise RuntimeError(log[-1800:])


def main(engine):
    if sys.platform not in ("linux", "win32"):
        raise RuntimeError("This isolated fixture supports Windows and Linux")
    with tempfile.TemporaryDirectory(prefix="duel-upgrade-") as profile:
        env = dict(os.environ)
        for key in ["APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"]:
            env[key] = profile
        env.pop("DTM_RIVALRY_SFX", None)
        root = Path(profile)
        folder = root / ("Godot" if os.name=="nt" else "godot") / "app_userdata" / "Don't Touch Me"
        folder.mkdir(parents=True)
        launch(engine, env, "450x756")
        if snapshot(folder):
            raise RuntimeError("A clean boot created player data before play")
        save = {"format":"dtm-save", "schema":1, "sections":{"unknown":{"version":9,"data":[9]}}}
        for name in ["save.json", "save.json.previous", "settings.cfg"]:
            (folder / name).write_text(json.dumps(save))
        (folder / "save.json.tmp").write_bytes(b"incomplete companion write")
        for slot in range(2):
            memory = dict(touches=20+slot, blocks=15, victories=2, losses=1, streak=1, best=2,
                          skills=["Wind-up toy"], tricked=False, muted=True, slow=False,
                          known=255, bet=1, opening=3, pair=-1)
            (folder / f"rematch{slot}.json").write_text(json.dumps(dict(generation=slot+2,memory=memory)))
        expected = snapshot(folder)
        for size in ("450x756","900x504"):
            launch(engine, env, size)
            if snapshot(folder) != expected:
                raise RuntimeError("Unexpected profile change on startup")
        print("PASS: duel entry, clean startup, preserved legacy and rematch files in both layouts")


if __name__ == "__main__":
    main(sys.argv[1])
