# Audio coverage inventory

Companion to [plans/audio-pass.md](../plans/audio-pass.md). Levels are the bank's `volume_db` on
material normalised to about −16 dB mean (the purchased takes), or the event map's level on its
own stream. "Before" is `main` at `838aa4c`.

## 1. Purchased libraries

### Cozy SFX Complete (Spaceyyy): 4,034 WAV sounds in 844 take groups

| Category | Sounds | Groups | Relevance to this game | Used |
|---|---:|---:|---|---|
| 01 UI Sounds | 338 | 64 | Buttons, toggles, sliders, menus, inventory, rewards, notifications | Yes: 16 groups |
| 02 Farm SFX | 151 | 26 | `drink`, `eat` (soft animal drink/eat) | Yes: 2 |
| 03 Cafe & Kitchen SFX | 242 | 40 | Cups, pouring, kettle, stirring, café ambience | Yes: `cup-place` |
| 04 RPG SFX | 52 | 49 | Book page, chests, jingles | Alternatives only |
| 05 Halloween SFX | 212 | 35 | Spooky; one cat meow (wrong character) | No |
| 06 Retro SFX | 316 | 49 | 8-bit; clashes with the soft style | No |
| 07 Story SFX | 50 | 49 | Page turns, book close, soft whoosh, blush, giggle | Yes: 3 |
| 08 Beach SFX | 40 | 35 | Outdoor | No |
| 09 Space SFX | 255 | 46 | Sci-fi | No |
| 10 Footsteps | 140 | 20 | Steps and landings on 10 surfaces | Yes: carpet steps and landings |
| 11 Jingles | 40 | 40 | Warm and bright stingers | Yes: 3 warm |
| 12 Nature SFX & Ambience | 228 | 36 | Room tone loops (fireplace, rain), wind, fire | Yes: `fireplace-room` |
| 13 Holiday SFX | 225 | 38 | Treat crunch, ribbon, wrapping, fireplace room loop | Yes: 2 |
| 14 City & Town SFX | 116 | 20 | Outdoor | No |
| 15 Winter & Holiday SFX | 221 | 36 | Floorboard creak, hearth, cabin | Alternatives only |
| 16 Sci-Fi & Aliens SFX | 237 | 38 | Sci-fi | No |
| 17 Medieval Forge & Tavern SFX | 210 | 37 | Tavern, forge | No |
| 18 Vehicles & Garage SFX | 269 | 52 | Vehicles | No |
| 19 Magic & Fantasy SFX | 227 | 44 | Spellbook page, sparkles, chimes | Yes: `spellbook-page` |
| 20 Combat & Impacts SFX | 208 | 40 | Whooshes | Yes: `dash-whoosh` |
| 21 Sports & Games SFX | 257 | 50 | Board-game pieces, dice | No |

Format: WAV, mostly 44.1 kHz/16-bit mono, normalised, with silence at both ends. Ambience loops
are stereo, seamless and 30–40 s long. The pack also has a Godot sound-bank script; it is not used,
because the game already has its own manager, buses and mute rules.

### Cozy Music Complete (Spaceyyy): 134 seamless loops from 17 packs

Space (Vol. 1 and 2), lo-fi beats, café, farm, fantasy, battle, dungeon, island, ocean, puzzle,
chiptune, holiday, spooky, story, town and zen. Each comes in OGG and MP3, and almost every track
has a melody-free `-calm` version of the same length. **Used:** twelve calm loops from Lo-fi Beats
(`bedroom-desk`, `cat-nap`, `window-seat`, `sunday-morning`, `autumn-walk`, `late-night-study`),
Café (`rainy-window`, `tea-garden`), Story (`heartwarming`), Farm (`winter-cottage`, `firefly-night`)
and Town (`corner-cafe`).

**Total in use** is 155 effect takes, 5 ambience takes and 12 music loops.
The original selection contained five unreferenced fanfares and two unreferenced page turns.
The Alpha routes these through achievement and reading respectively. New variants share the
existing cooldowns, priority, mute, music gap and volume controls.

## 2. Coverage by interaction

| Area | Interaction | Before | After (event: takes, source group) | Level | Notes |
|---|---|---|---|---:|---|
| Petting | Touch the blob (17 contact events) | One generated click, ±3% pitch | Same events with 6 takes: `click-bubble` (UI) | −16 (takes −8 dB at import) | Fixed the repetition |
| Petting | Stroke while petting | — | `pet.stroke`: 5 `hover-bubble` (UI) | −30 | One per 90 px of stroke |
| Affection | Petting ends well | — | `pet.happy`: 5 `heart` (UI rewards) | −27 | Cooldown 1.8 s |
| Annoyance | Rub refused, blob turns away | — | `pet.refuse`: `whoosh-soft` (Story) | −30 | |
| Reactions | Irritated, don't, shake, stop, wake voices | CC0/MIT voices | Unchanged | — | Other reaction voices stay disabled, as on main |
| Reactions | Slide, sign, box, run, puffer huff | Generated/original effects | Unchanged | — | |
| Walking | Each hop lands | — | `walk.step`: 9 `step-carpet` (Footsteps) | −27 | |
| Jumping | Jump landing | Generated thump | `jump.land` with 5 takes: `land-carpet` | −16 (takes −8 dB at import) | Take-off has the touch sound |
| Zoomies | Wind-up | — | `zoom.wind_up`: 5 `dash-whoosh` (Combat) | −27 | |
| Zoomies | Dash | — | `zoom.step`: 9 `step-carpet` | −30 | Each dash stride replaces the ordinary step |
| Zoomies | Landing | — | `zoom.land`: 5 `land-carpet` | −18 | |
| Zoomies | Panting | — | **Gap** | | Needs a creature vocalisation |
| Sleeping | Falls asleep | Kitten clip | Unchanged; ambience −4.5 dB and music −9 dB while asleep | | |
| Sleeping | Snoring/breathing | — | **Gap** | | Needs a creature vocalisation |
| Waking | Touch-wake | Wake voice and contact | Unchanged | | |
| Waking | Wakes by itself | — | `wake.stir`: `whoosh-soft` | −33 | |
| Stretching | Big stretch | Original vowel cue | Unchanged | | |
| Yawning | Yawn idle | — | **Gap** | | Needs a creature vocalisation |
| Bed | Settles into a bed | — | `bed.enter`: 5 `land-carpet` | −21 | |
| Reading | Lift book | — | `read.lift`: 5 `item-pick` (UI) | −30 | |
| Reading | Two page turns | — | `read.page`: 5 spellbook and 2 story pages | −27 | At 1.8 s and 3.6 s |
| Reading | Put book back | — | `read.close`: `book-close` (Story) | −27 | |
| Tea | Preparation | — | Not applicable | | The game has no preparation step; kettle and pour sounds are available if one is added |
| Tea | Lift and set down cup | — | `tea.cup`: 6 `cup-place` (Café) | −27 | |
| Tea | Two blows | — | `tea.blow`: `whoosh-soft` | −33 | |
| Tea | Two sips | — | `tea.sip`: 6 `drink` (Farm) | −30 | |
| Tea | Contented sigh | — | **Gap** | | Needs a creature vocalisation |
| Eating | Three bites | — | `snack.bite`: 6 `treat-crunch` (Holiday) | −24 | |
| Eating | Chewing | — | `snack.chew`: 6 `eat` (Farm) | −30 | |
| Knitting | Lift needles | — | `knit.lift`: 5 `item-pick` | −30 | |
| Knitting | Stitches | — | `knit.stitch`: 8 `click-wood` (UI) | −36 | Every 0.45 s while stitching, silent while watching the yarn, ±8% pitch |
| Knitting | Yarn ball rolls | — | `knit.roll`: 6 `ribbon-slide` (Holiday) | −30 | Only when it rolls |
| Knitting | Put down | — | `knit.done`: 5 `item-drop` (UI) | −33 | |
| Furniture | Place or move a piece | — | `furniture.place`: 5 `item-drop` | −24 | |
| Furniture | Arrange mode opens/closes | — | Button click | −24 | |
| Wardrobe | Put on / take off | — | `wardrobe.equip` / `wardrobe.unequip`: 5 `equip` / 5 `unequip` (UI) | −24 | |
| Menus | Buttons | — | `ui.click`: 6 `click-soft` (UI) | −24 | Mouse, touch and keyboard |
| Menus | Toggles | — | `ui.toggle_on` / `ui.toggle_off`: 5 each | −24 | |
| Menus | Volume sliders | — | `ui.slider`: 6 `slider-tick` | −30 | Every 72 ms at most |
| Menus | Menu panel opens/closes | — | `ui.menu_open` / `ui.menu_close`: 5 each | −27 | Replaces the click that opened it |
| Menus | Handbook opens | — | `ui.book`: 5 `page-turn` (UI) | −27 | |
| Menus | Missed tap on the room | Generated click | Unchanged | | |
| Notices | A notice appears | — | `ui.notice`: 5 `notify-chime` (UI) | −27 | Not with a discovery |
| Discoveries | Discovery presented | — | `discovery.found`: warm and bright discovery jingles | −24 | |
| Rewards | Reward reveal | — | `reward.reveal`: warm and bright item jingles | −24 | Side Table, Nightcap or Soft Scarf reveal |
| Achievements | Achievement | — | `achievement`: warm and bright achievement jingles and 5 fanfares | −24 | Humming unlocks Activities |
| Duet | Companion duet tones | Synthesized | Unchanged; music fades out during the duet | | |
| Humming | Humming idle | Original melody | Unchanged; music fades out while humming | | |
| Start | Game start | Generated chime | Unchanged | | |
| Ambience | Room tone | — | Fireplace room loop, 5 takes (one per session) | −27 | Environment bus |
| Music | Background music | — | Twelve calm loops, once each, 36–72 s gaps | −30 | Music bus |

## 3. Remaining gaps and what they need

The packs have no character vocalisations that suit the blob. These stay silent: yawn,
microsleep, fighting sleep, sleep twitch, snoring, sigh after tea, savouring, panting after
zoomies. Original character vocalizations are deferred to a separate design milestone. Tea preparation, shop and purchase sounds have no matching gameplay on `main`.
