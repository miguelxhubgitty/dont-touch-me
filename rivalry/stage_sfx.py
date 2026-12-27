"""Prepare optional desktop effects for the duel, outside the staged game.

Usage: python rivalry/stage_sfx.py path/to/cozy-sfx-complete-wav.zip
The project manifest supplies provenance and the approved archive digest.
Only the indicated effects are read. Never distribute the cache.
"""
import array
import hashlib
import io
import json
import math
from pathlib import Path
import struct
import sys
import wave
import zipfile

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "test-output" / "rivalry-sfx"
UI = "01 UI Sounds/"
HITS = "20 Combat & Impacts SFX/"
# Count zero denotes a single, unnumbered take.
TAKES = {
    "book": ("07 Story SFX/book-close", 0),
    "touch": (UI + "buttons-toggles/click-bubble", 3),
    "equip": (UI + "inventory-items/equip", 2),
    "step": (HITS + "blocks-dodges/stumble-step", 2),
    "slice": ("04 RPG SFX/sword-swing", 2),
    "jab": (HITS + "whooshes-swings/fist-whoosh", 2),
    "bait": (HITS + "whooshes-swings/fast-swish", 2),
    "thud": (HITS + "blocks-dodges/block-thud", 2),
    "parry": (HITS + "blocks-dodges/parry-clack", 3),
    "perfect": (HITS + "combat-feedback/parry-perfect", 2),
    "mitt": (HITS + "punches-hits/punch-light", 2),
    "cover": (UI + "inventory-items/bag-open", 2),
    "toss": ("07 Story SFX/whoosh-soft", 0),
    "bat": ("21 Sports & Games SFX/ball-sports/bat-crack", 2),
    "water": ("08 Beach SFX/splash-big", 0),
    "glass": ("02 Farm SFX/weather-nature/splash", 2),
    "drip": ("12 Nature SFX & Ambience/water/water-drip", 3),
    "duck": ("13 Holiday SFX/toys-treats/toy-squeak", 3),
    "stamp": (UI + "coins-rewards/star", 2),
    "prize": (UI + "notifications-alerts/achievement", 2),
    "wind": (UI + "coins-rewards/unlock", 2),
}


def prepare(payload):
    """Bring the loudest 90 ms to -13 dB RMS at most, and cap peaks at -3."""
    with wave.open(io.BytesIO(payload)) as f:
        width, hz = f.getsampwidth(), f.getframerate()
        if width not in (2, 3) or f.getnchannels() != 1 or f.getnframes() > 2 * hz:
            raise ValueError("Expected a short mono PCM take")
        raw = f.readframes(f.getnframes())
    if width == 3:
        raw = b"".join(raw[i+1:i+3] for i in range(0, len(raw), 3))
    pcm = array.array("h", raw)
    if sys.byteorder != "little":
        pcm.byteswap()
    n = min(len(pcm), round(hz * 0.09))
    rms = math.sqrt(max(sum(x*x for x in pcm[i:i+n]) for i in range(0, len(pcm), n//2)) / n)
    peak = max(map(abs, pcm))
    gain = min(32767 * 10**(-3/20) / peak, 32767 * 10**(-13/20) / rms)
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setparams((1, 2, hz, 0, "NONE", "not compressed"))
        w.writeframes(struct.pack(f"<{len(pcm)}h", *(round(x*gain) for x in pcm)))
    return buf.getvalue()


def main(src):
    bank = json.loads((ROOT / "tools/audio/licensed_audio.json").read_text(encoding="utf8"))["sources"]["cozy-sfx"]
    with src.open("rb") as f:
        if src.stat().st_size != bank["bytes"] or hashlib.file_digest(f, "sha256").hexdigest() != bank["sha256"]:
            raise ValueError("Unrecognized sound archive")
        if CACHE.resolve() != CACHE:
            raise ValueError("Keep the cache inside the worktree")
        CACHE.mkdir(parents=True, exist_ok=True)
        receipt = {}
        with zipfile.ZipFile(f) as archive:
            for name, (path, count) in TAKES.items():
                receipt[name] = []
                for i in range(max(1, count)):
                    suffix = f"-{i+1}" if count else ""
                    member = f"Cozy SFX Complete/{path}{suffix}.wav"
                    clip = prepare(archive.read(member))
                    out = CACHE / f"{name}-{i}.wav"
                    if not out.exists():
                        out.write_bytes(clip)
                    digest = hashlib.sha256(clip).hexdigest()
                    if hashlib.sha256(out.read_bytes()).hexdigest() != digest:
                        raise ValueError(f"Different cached take {out.name}")
                    receipt[name].append(digest)
        (CACHE / "takes.json").write_text(json.dumps(receipt, indent=2), encoding="utf8")
        print(f"Verified {sum(map(len, receipt.values()))} private takes for {len(receipt)} actions")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
