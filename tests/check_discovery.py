"""Exercise the muted first visit and reopen the same profile in a separate Godot process."""

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROFILE_VARS = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "DTM_TEST_PROFILE")


def check_launcher(godot, fixture):
    # An existing project cache may lack imports after branch changes or sidecar cleanup.
    (fixture / ".godot").mkdir(parents=True)
    (fixture / "tests").mkdir()
    shutil.copyfile(ROOT / "tests/playtest.ps1", fixture / "tests/playtest.ps1")
    (fixture / "project.godot").write_text('''config_version=5
[application]
config/name="Launcher regression"
run/main_scene="res://startup.tscn"
[rendering]
renderer/rendering_method="gl_compatibility"
''', encoding="utf-8")
    (fixture / "startup.tscn").write_text('''[gd_scene format=3]
[ext_resource type="Script" path="res://startup.gd" id="1"]
[node name="Startup" type="Node"]
script = ExtResource("1")
''', encoding="utf-8")
    (fixture / "startup.gd").write_text('''extends Node
const ICON = preload("res://icon.svg")
func _ready() -> void:
	assert(ICON.get_width() == 8 and "--dtm-playtest=discovery" in OS.get_cmdline_user_args())
	print("LAUNCHER_IMPORTED_AND_FORWARDED_DISCOVERY")
''', encoding="utf-8")
    (fixture / "icon.svg").write_text('<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"/>', encoding="utf-8")
    # Headless CI uses the real executable through a small shell wrapper.
    env = {**os.environ, "DTM_LAUNCHER_TEST_GODOT": godot}
    shim = fixture / ("headless.cmd" if os.name == "nt" else "headless")
    shim.write_text('@"%DTM_LAUNCHER_TEST_GODOT%" --headless %*\n' if os.name == "nt" else
                    '#!/bin/sh\nexec "$DTM_LAUNCHER_TEST_GODOT" --headless "$@"\n', encoding="utf-8")
    if os.name != "nt":
        shim.chmod(0o700)
    result = subprocess.run(
        ["pwsh", "-NoProfile", "-File", str(fixture / "tests/playtest.ps1"), "-Feature", "discovery",
         "-Fresh", "-Godot", str(shim), "-QuitAfterFrames", "9"],
        env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=45,
    )
    if result.returncode or "LAUNCHER_IMPORTED_AND_FORWARDED_DISCOVERY" not in result.stdout:
        raise AssertionError(f"launch with missing imports failed\n{result.stdout}\n{result.stderr}")
    print("PASS: playtest launcher completes missing imports and forwards the discovery flag")


def run(godot, profile, mode, *flags, script="discovery", player_profile=False, screenshots=None):
    profile.mkdir(parents=True, exist_ok=True)
    env = {**os.environ, **dict.fromkeys(PROFILE_VARS, str(profile))}
    if player_profile:
        env.pop("DTM_TEST_PROFILE")
        env["DTM_PLAYER_PROBE_ROOT"] = str(profile)
    if screenshots:
        env["DTM_PLAYER_SCREENSHOTS"] = str(screenshots)
    result = subprocess.run(
        [godot, *([] if screenshots else ["--headless"]), "--audio-driver", "Dummy", "--path", str(ROOT),
         "--script", f"res://tests/{script}.gd", "--", mode, *flags],
        env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=30,
    )
    if result.returncode or result.stderr:
        raise AssertionError(f"{mode} returned {result.returncode}\n{result.stdout}\n{result.stderr}")
    print(result.stdout.strip())

def verify_player(godot, profile, screenshots=None):
    run(godot, profile, "player", player_profile=True, screenshots=screenshots)
    save, = profile.rglob("save.json")
    first = json.loads(save.read_text(encoding="utf-8"))
    owned = first["sections"]["customization"]["data"]["owned"]
    assert owned == {"bed-demo": 1, "stool-stock-demo": 1, "nightcap": 1, "day-cap": 1, "woven-mat": 1, "soft-scarf": 1}
    assert first["sections"]["discoveries"]["data"]["sleeping"] == {"reward": "nightcap"}
    assert first["sections"]["discoveries"]["data"]["big-stretch"] == {"reward": "soft-scarf"}
    run(godot, profile, "player-return", "--dtm-playtest=combined", "--dtm-spatial",
        "--dtm-spatial-orthographic", "--dtm-spatial-fallback", "--dtm-annoyance-meter",
        player_profile=True, screenshots=screenshots)
    assert json.loads(save.read_text(encoding="utf-8")) == first

def verify_player_companion(godot, profiles, screenshots=None):
    for mode in ("player-tune", "player-catchup"):
        run(godot, profiles / "first-tune", mode, script="companion", player_profile=True)
    companion = profiles / "player-companion"
    run(godot, companion, "player-duet", script="companion", player_profile=True)
    run(godot, companion, "player-memory", script="companion", player_profile=True, screenshots=screenshots)
    save, = companion.rglob("save.json")
    legacy = json.loads(save.read_text(encoding="utf-8"))
    legacy["sections"]["discoveries"]["data"].pop("tune-together")
    legacy["sections"]["customization"]["data"]["owned"].pop("side-table")
    previous = profiles / "legacy-duet"
    legacy_save = previous / save.relative_to(companion)
    legacy_save.parent.mkdir(parents=True)
    legacy_save.write_text(json.dumps(legacy), encoding="utf-8")
    run(godot, previous, "player-memory", script="companion", player_profile=True)
    promoted = json.loads(legacy_save.read_text(encoding="utf-8"))
    assert promoted["sections"]["customization"]["data"]["owned"]["side-table"] == 1
    assert promoted["sections"]["customization"]["data"]["placed"] == legacy["sections"]["customization"]["data"]["placed"]
    assert promoted["sections"]["companion"] == legacy["sections"]["companion"]
    relationship = profiles / "player-relationship"
    run(godot, relationship, "player-visit", script="relationship", player_profile=True)
    run(godot, relationship, "player-return", script="relationship", player_profile=True)


def verify(godot, profiles):
    check_launcher(godot, profiles / "launcher")
    flag = "--dtm-playtest=discovery"
    visit = profiles / "first-visit"
    run(godot, visit, "first", flag)
    save, = visit.rglob("save.json")
    complete = json.loads(save.read_text(encoding="utf-8"))
    assert complete["sections"]["discoveries"]["data"]["sleeping"] == {"reward": "nightcap"}
    assert complete["sections"]["customization"]["data"]["owned"] == {"nightcap": 1}
    run(godot, visit, "return", flag)

    # Simulate loss of the process between moving the old save aside and promoting .tmp.
    # The old envelope has neither the receipt nor the grant, the candidate has both.
    pending = save.with_name("save.json.tmp")
    save.rename(pending)
    previous = save.with_name("save.json.previous")
    original = json.loads(pending.read_text(encoding="utf-8"))
    del original["sections"]["discoveries"]["data"]["sleeping"]
    original["sections"]["customization"]["data"]["owned"].clear()
    original["sections"]["customization"]["data"]["equipped"].clear()
    previous.write_text(json.dumps(original), encoding="utf-8")
    run(godot, visit, "return", flag)
    assert not pending.exists() and json.loads(save.read_text(encoding="utf-8")) == complete
    print("PASS: interrupted promotion recovers the receipt and the item together")

    newer = json.loads(save.read_text(encoding="utf-8"))
    newer["sections"]["discoveries"]["version"] = 2
    newer["sections"]["customization"]["data"]["owned"].clear()
    newer["sections"]["customization"]["data"]["equipped"].clear()
    save.write_text(json.dumps(newer), encoding="utf-8")
    run(godot, visit, "newer", flag)
    assert json.loads(save.read_text(encoding="utf-8")) == newer
    run(godot, profiles / "refused", "refused", flag)
    run(godot, profiles / "preowned", "preowned", flag)
    run(godot, profiles / "combined", "bed", "--dtm-playtest=combined", "--dtm-discovery", "--dtm-spatial")
    run(godot, profiles / "ordinary", "ordinary")
    if os.name == "nt":
        verify_player(godot, profiles / "windows-player")
        verify_player_companion(godot, profiles)
        for mode in ("player-activities", "player-activities-landscape"):
            run(godot, profiles / mode, mode, script="room_activities", player_profile=True)
            save, = (profiles / mode).rglob("save.json")
            receipts = json.loads(save.read_text(encoding="utf-8"))["sections"]["discoveries"]["data"]
            assert receipts.get("reading") == {}, receipts  # first reveal acknowledged with Later
            for note in ("zoomies", "tea", "snack", "knitting"):
                assert receipts.get(note) == {"pending": "note"}, receipts
        print("PASS: acknowledged reading and all four unread routines survive as distinct discoveries")
    for mode in ("activities", "activities-procedural"):  # Both renderers.
        run(godot, profiles / mode, mode, "--dtm-playtest=combined", "--dtm-discovery", "--dtm-spatial",
            "--dtm-companion", "--dtm-handbook", "--dtm-relationship", script="room_activities")

    m2 = ("--dtm-playtest=discovery", "--dtm-companion")
    companion = profiles / "companion"
    run(godot, companion, "duet", *m2, "--dtm-relationship", script="companion")
    save, = companion.rglob("save.json")
    committed = json.loads(save.read_text(encoding="utf-8"))
    older = json.loads(save.read_text(encoding="utf-8"))
    older["sections"]["companion"]["data"]["choices"].pop()
    pending = save.with_name("save.json.tmp")
    save.rename(pending)
    save.with_name("save.json.previous").write_text(json.dumps(older), encoding="utf-8")
    run(godot, companion, "resume", *m2, script="companion")
    assert not pending.exists() and json.loads(save.read_text(encoding="utf-8")) == committed
    run(godot, profiles / "companion-floor", "floor", *m2, script="companion")
    run(godot, profiles / "companion-bed", "bed", "--dtm-playtest=combined", "--dtm-discovery",
        "--dtm-spatial", "--dtm-companion", script="companion")
    run(godot, profiles / "companion-isolation", "isolation", "--dtm-companion", script="companion")

    m3 = (*m2, "--dtm-handbook")
    combined_m3 = ("--dtm-playtest=combined", "--dtm-discovery", "--dtm-spatial", "--dtm-companion", "--dtm-handbook")
    handbook = profiles / "handbook"
    run(godot, handbook, "fresh", *combined_m3, script="handbook")
    run(godot, handbook, "complete", *combined_m3, script="handbook")
    run(godot, profiles / "handbook-quiet", "quiet", flag, "--dtm-handbook", script="handbook")
    run(godot, companion, "returning", *m3, script="handbook")
    assert json.loads(save.read_text(encoding="utf-8")) == committed
    run(godot, profiles / "handbook-skip", "skip", flag, "--dtm-handbook", script="handbook")
    run(godot, profiles / "handbook-skip", "skipped", flag, "--dtm-handbook", script="handbook")
    run(godot, visit, "uncertain", *m3, script="handbook")
    run(godot, profiles / "handbook-isolation", "isolation", "--dtm-handbook", script="handbook")

    relationship = profiles / "relationship"
    relationship_flags = (*combined_m3, "--dtm-relationship", "--dtm-annoyance-meter")
    for mode in ("continuity", "continuity-wide-fallback"):
        run(godot, profiles / mode, mode, *relationship_flags, script="pose_continuity")
    run(godot, relationship, "visit", *relationship_flags, script="relationship")
    relationship_save, = relationship.rglob("save.json")
    previous = json.loads(relationship_save.read_text(encoding="utf-8"))
    assert previous["sections"]["relationship"]["data"] == {"approached": True, "gave_space": True}
    run(godot, relationship, "return", *relationship_flags, script="relationship")
    restored = json.loads(relationship_save.read_text(encoding="utf-8"))
    assert restored["sections"]["relationship"] == previous["sections"]["relationship"]
    assert restored["sections"]["customization"] == previous["sections"]["customization"]
    assert restored["sections"]["discoveries"]["data"] == {**previous["sections"]["discoveries"]["data"], "personal-space": {}}
    previous = restored
    previous["sections"]["relationship"]["version"] = 2
    previous["sections"]["relationship"]["data"] = {"future": "keep"}
    relationship_save.write_text(json.dumps(previous), encoding="utf-8")
    run(godot, relationship, "future", *relationship_flags, script="relationship")
    assert json.loads(relationship_save.read_text(encoding="utf-8")) == previous
    run(godot, profiles / "relationship-first", "first-minutes", *relationship_flags, script="relationship")
    legacy = profiles / "relationship-legacy"
    legacy_save = legacy / save.relative_to(companion)
    legacy_save.parent.mkdir(parents=True)
    legacy_save.write_text(json.dumps(committed), encoding="utf-8")
    run(godot, legacy, "legacy", *m3, "--dtm-relationship", script="relationship")
    assert json.loads(legacy_save.read_text(encoding="utf-8")) == committed
    run(godot, profiles / "relationship-isolation", "isolation", "--dtm-relationship", script="relationship")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", help="Path to the Godot executable")
    arguments = parser.parse_args()
    output = ROOT / "test-output"
    output.mkdir(exist_ok=True)
    (output / ".gdignore").touch(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="discovery-", dir=output) as directory:
        verify(arguments.godot, Path(directory))
