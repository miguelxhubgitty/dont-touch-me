"""Extract the purchased sounds the game uses into audio/licensed/ (gitignored).

The repository is public and the Cozy licences forbid redistributing the sounds as assets, so
the audio is never committed. This script reads the owner's original archives (never modifies
them), checks each archive's SHA-256 against tools/audio/licensed_audio.json, and writes the
processed files plus audio/licensed/IMPORTED.json (what was written, with output hashes).

    python tools/audio/import_licensed_audio.py --archives "<folder holding both archives>"

Needs ffmpeg with libvorbis on PATH. Without the archives the game simply stays on its
existing sounds (scripts/room_sound.gd and audio_manager.gd skip missing licensed files).
"""
import argparse, hashlib, io, json, os, subprocess, sys, tempfile, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MANIFEST = os.path.join(ROOT, "tools", "audio", "licensed_audio.json")
OUT = os.path.join(ROOT, "audio", "licensed")


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def encode(data, target, gain_db):
    with tempfile.TemporaryDirectory() as scratch:
        source = os.path.join(scratch, "in.wav")
        with open(source, "wb") as handle:
            handle.write(data)
        command = ["ffmpeg", "-v", "error", "-y", "-i", source]
        if gain_db:
            command += ["-af", "volume=%sdB" % gain_db]
        command += ["-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1", target]
        subprocess.run(command, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--archives", required=True, help="folder holding the purchased archives")
    parser.add_argument("--check", action="store_true", help="verify archives only; write nothing")
    args = parser.parse_args()
    manifest = json.load(open(MANIFEST, encoding="utf-8"))
    archives = {}
    for key, source in manifest["sources"].items():
        path = os.path.join(args.archives, source["archive"])
        if not os.path.isfile(path):
            sys.exit("Missing archive: %s" % path)
        actual = sha256(path)
        if actual != source["sha256"]:
            sys.exit("SHA-256 mismatch for %s: %s" % (path, actual))
        archives[key] = zipfile.ZipFile(path)
        print("verified", source["archive"])
    if args.check:
        return
    packs = {}
    written = []
    for entry in manifest["files"]:
        archive = archives[entry["source"]]
        if "pack" in entry:
            if entry["pack"] not in packs:
                packs[entry["pack"]] = zipfile.ZipFile(io.BytesIO(archive.read(entry["pack"])))
            pack = packs[entry["pack"]]
            name = next(n for n in pack.namelist() if n.endswith("/" + entry["path"]) or n == entry["path"])
            data = pack.read(name)
        else:
            data = archive.read(entry["path"])
        target = os.path.join(OUT, *entry["out"].split("/"))
        os.makedirs(os.path.dirname(target), exist_ok=True)
        if entry["path"].endswith(".ogg"):
            with open(target, "wb") as handle:
                handle.write(data)
        else:
            encode(data, target, entry.get("gain_db", 0))
        written.append({"out": entry["out"], "sha256": sha256(target)})
    with open(os.path.join(OUT, "IMPORTED.json"), "w", encoding="utf-8", newline="\n") as handle:
        json.dump({"manifest_sha256": sha256(MANIFEST), "files": written}, handle, indent=1)
    print("wrote %d files to %s" % (len(written), OUT))


if __name__ == "__main__":
    main()
