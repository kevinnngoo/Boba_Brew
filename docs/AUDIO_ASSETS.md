# Audio & Asset Registry

All visuals are procedural Roblox parts + built-in fonts/materials. **No free models, no external meshes,
no decals, no third-party scripts.** Emoji glyphs are rendered by Roblox's text system.

## Audio — 24 sounds from Roblox's licensed library (picked 2026-12-04)
All IDs are in `src/shared/Config/Audio.luau`. **Source rule:** only Roblox's official licensed partner
accounts, which Roblox provides free for use in experiences:
**ProSoundEffects** (user 7462895450) for effects and ambience, **APMOfficial** (user 7462718749) for music.
Random user uploads were rejected even when they looked right — many are ripped from other games.

**How they were checked:** found with the Creator Store (toolbox) API, creator confirmed for every ID,
file downloaded to confirm it is public, real and not silent (one "pop" candidate was near-silent
and dropped), loudness measured, and the volume set from it so effects sit at a similar level.
Longer files play a window (`start`/`length`) via `PlaybackRegion`.
**Not done: nobody has listened to them.** Names and measurements are not taste — swap anything
that sounds wrong (edit the id/volume in `Audio.luau`; the Creator Store link shows a preview).
Music tags were machine-screened for vocals; none were flagged, but confirm by ear.

### Sound effects
| Key | Plays on | Asset | Window | Volume |
|---|---|---|---|---|
| Sfx.ui_click | buttons | [9119717529](https://create.roblox.com/store/asset/9119717529) Switch Click On Or Off Toggle Button 1 | whole | 0.33 |
| Sfx.ui_open | panels open | [9119669065](https://create.roblox.com/store/asset/9119669065) Suction Pop 4 | whole | 0.28 |
| Sfx.cup_place | pick a cup | [9117477790](https://create.roblox.com/store/asset/9117477790) Plastic Cup 2 | whole | 1.14 |
| Sfx.pour | add tea/mix-ins, ice & sugar | [9119952462](https://create.roblox.com/store/asset/9119952462) Tea Pot Pour 3 | 0.2–1.05 s | 0.4 |
| Sfx.kettle_bubble | steeping | [9120500629](https://create.roblox.com/store/asset/9120500629) Water Boil 1 | 8–10.5 s | 0.6 |
| Sfx.pearls_drop | toppings | [9114185957](https://create.roblox.com/store/asset/9114185957) Dropping Beads 4 | whole | 1.5 |
| Sfx.ice_rattle | ice | [9125610927](https://create.roblox.com/store/asset/9125610927) Ice Cubes Drop Falling To Floor Few At A Time | whole | 0.61 |
| Sfx.shake | each shake tap | [9114862833](https://create.roblox.com/store/asset/9114862833) Ice Cube Pour 2 | 0.2–1.1 s | 0.21 |
| Sfx.seal_click | seal | [9113650981](https://create.roblox.com/store/asset/9113650981) Button Push 1 | whole | 1.43 |
| Sfx.straw_pop | straw | [9119669074](https://create.roblox.com/store/asset/9119669074) Suction Pop 5 | whole | 0.38 |
| Sfx.coins | paid | [9113728625](https://create.roblox.com/store/asset/9113728625) Cash Register 1 | whole | 0.56 |
| Sfx.happy_customer | 1–2★ serve | [9126073001](https://create.roblox.com/store/asset/9126073001) Synth Sparkle Tone High Pitch Bell Tone Ding | 0.1–1.15 s | 0.71 |
| Sfx.recipe_discovered | secret recipe | [9119447936](https://create.roblox.com/store/asset/9119447936) Sparkle Bell Tree Wind Chimes 1 | 0.3–3.8 s | 1.5 |
| Sfx.upgrade | purchase / level up | [9114058586](https://create.roblox.com/store/asset/9114058586) Desk Bell Counter Service 7 | 0.15–1.95 s | 0.84 |
| Sfx.perfect | 3★ / perfect timing | [9125635426](https://create.roblox.com/store/asset/9125635426) Magical Exit Sparkling Pass Bys Clinking Chimes | 0.05–2.25 s | 0.37 |
| Sfx.gentle_oops | mistakes | [9120222027](https://create.roblox.com/store/asset/9120222027) Toy Squeak 1 | whole | 0.24 |

### Music (shop playlist, shuffled, no immediate repeats) — APMOfficial
| Asset | Title | Album | Volume |
|---|---|---|---|
| [9046598930](https://create.roblox.com/store/asset/9046598930) | Watching the Garden Grow (a) | Warm and Whimsical | 0.37 |
| [9047104336](https://create.roblox.com/store/asset/9047104336) | Sunday In Bed | LOFI HIP HOP | 0.19 |
| [9046599262](https://create.roblox.com/store/asset/9046599262) | Pizzicato Spritz (a) | Warm and Whimsical | 0.4 |
| [9046864489](https://create.roblox.com/store/asset/9046864489) | Violet Clouds | LoFi Chill | 0.26 |
| [9046598523](https://create.roblox.com/store/asset/9046598523) | Playful Pirouettes (a) | Warm and Whimsical | 0.49 |
| [9047105702](https://create.roblox.com/store/asset/9047105702) | Light Dreamer | LOFI HIP HOP | 0.22 |

### Ambience — ProSoundEffects
| Key | Asset | Volume | Status |
|---|---|---|---|
| birds_wind | [9116971178](https://create.roblox.com/store/asset/9116971178) Morning Forest Birds 3 | 0.19 | loops everywhere |
| cafe_murmur | [9112862817](https://create.roblox.com/store/asset/9112862817) Restaurant Ambience 4 | 0.25 | reserved, not played yet |

Status: 24 / 24 slots filled · 0 verified by ear.
