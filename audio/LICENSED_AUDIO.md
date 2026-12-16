# Purchased audio: provenance and licensing

The room soundscape ([plans/audio-pass.md](../plans/audio-pass.md)) uses sounds from two packs the
owner bought. **The audio files are never committed.** This repository is public, and both licences
forbid redistributing the sounds "as assets", edited or not. Only the code, the event lists and this
record are in Git. Without the purchased files the game keeps its existing sounds and the new layer
stays silent; that is what CI, fresh clones and the current web build hear.

## Sources

| Pack | Author | Archive (owner's copy, unchanged) | Bytes | SHA-256 |
|---|---|---|---:|---|
| Cozy SFX Complete (4,034 WAV sounds, 21 categories) | Spaceyyy | `cozy-sfx-complete-wav.zip` | 1,293,017,497 | `9650764e39d4fcb23fc47fde964eaefd89340cdb23797e2f0629101e955729f5` |
| Cozy Music Complete (134 loops, 17 packs, OGG and MP3) | Spaceyyy | `cozy-music-complete-complete-all.zip` | 465,054,293 | `5e4d875f141fe2829a3d16e137a53835ee6024395e81b2d1c9b0061770cbf437` |

The SFX archive's own README describes the pack; the music bundle's README lists every track. Both
packs are licensed by Spaceyyy.

## Licence terms (summary of each pack's LICENSE.txt)

- **May:** use in personal and commercial games, apps and videos; edit (cut, pitch, layer, combine,
  convert); use in any number of projects, with no royalties.
- **May not:** resell or redistribute the sounds or loops themselves as assets, edited or not (for
  example in another pack, on a free asset site, or in a public source repository); claim to have
  created them.
- **Credit:** appreciated, not required. Suggested credits for the game's notices:
  "Cozy SFX Complete by Spaceyyy" and "Cozy Music Complete by Spaceyyy".

Shipping them inside a compiled game is use in a game. Committing them here would be
redistribution, so they stay out of Git.

## Excluded material

The owner's download folder also holds five unrelated standalone MP3s (a song cover, "cute" and
"jelly blob" compilations, a "no copyright" retro set and a vlog cut). They are **not** to be
imported, edited or shipped; nothing in this game uses them.

## What is used and how it is made

[`tools/audio/licensed_audio.json`](../tools/audio/licensed_audio.json) lists every file used (172:
160 SFX and ambience takes, 12 music loops), its path inside the archive, its output path and any gain.
[`tools/audio/import_licensed_audio.py`](../tools/audio/import_licensed_audio.py):

1. checks each archive's SHA-256 and refuses on a mismatch;
2. reads the archives without changing them;
3. SFX: decodes each WAV and encodes Ogg Vorbis (quality 5) with ffmpeg, keeping channels and sample
   rate. The `click-bubble` and `land-carpet` takes get −8 dB so they match the levels the existing
   event map was balanced for. Nothing else is changed (no trims, no layering);
4. music: copies the pack's own `-calm` OGG loops byte for byte;
5. writes `audio/licensed/IMPORTED.json` with each output's SHA-256.

```powershell
python tools/audio/import_licensed_audio.py --archives "<folder holding both archives>"
```

`audio/licensed/` is gitignored. Godot imports the files like any other audio on the next editor
start or `godot --headless --import`.

## Release status

The normal release filters exclude the purchased folder, bank and manifest. On a dedicated
private release checkout only, the process setting DTM_PRIVATE_ALPHA=1 opts the release
tool into both the native player path and the runtime audio selection. Keep the setting
consistent across sync, validation and packaging. Never push generated private presets.
The importer verifies both archives. The release tool then checks the import receipt,
bank membership and each file hash. It rejects extra files and restricts the private target
list to Windows, Linux, Android and Web. The notice generator credits both Spaceyyy packs.

The source checks do not qualify a store package. Follow the [private export gates](../plans/audiovisual-candidate.md#licensed-audio-export-plan).
Inspect actual resources, check normal package exclusions, and listen on target hardware.
Require the browser lock and Web smoke test before releasing HTML5. Apple qualification is separate. No release signing or publication is implied.
