# Audio & Asset Registry

All visuals are procedural Roblox parts + built-in fonts/materials. **No free models, no external meshes,
no decals, no third-party scripts.** Emoji glyphs are rendered by Roblox's text system.

## 0.7.0-rc1 game-feel audit (which sound plays when)
No new asset IDs were added. Every moment below uses an ID from the table further down. Status ✅ means the
code path plays the sound (checked in code and partly in the smoke mock). **Nobody has listened to any of
them** (TESTING B38 and B66).

| Moment | Sound key | Where |
|---|---|---|
| Tea pour | `pour` (+ `kettle_bubble` while steeping) | StationPanel brewer |
| Milk | `milk_pour` (StyleSfx milk) | `AudioController.ingredient` |
| Syrup / flavour | `syrup_drip` (StyleSfx streak) | same |
| Pearls / toppings | `pearls_drop` (bead), `plop` (layer, jelly), `foam` | same |
| Ice | `ice_rattle` | Ice & Sugar station |
| Shake | `shake` | Shaker |
| Seal | `seal_click` | Sealer |
| Serve | `happy_customer` (1–2★) or `perfect` (3★), then `coins` | HUD result card |
| Tips | `tip_coins` | result card tip line, staff toasts |
| Secret discovered | `recipe_discovered` + confetti | HUD "discovered" |
| Recipe learned | `recipe_learned` | Menus buy |
| Hiring staff | `upgrade` (desk bell) | Menus buy (kind "hire") |
| Shop expansion | `upgrade` | Menus buy (kind "expand") |
| Level up / mastery | `upgrade` / `mastery` | HUD |
| Journal: new friend / Regular+ | `tip_coins` / `mastery` | HUD "journal" toast |
| Rush hour start / end | `upgrade` + confetti + music mood "upbeat" / `coins` + normal playlist | HUD "event" |
| Customer arrives | `door_chime` | Atmosphere |
| Menus / journal open | `book_open` (recipes, journal), `ui_open` | Menus.open |
| Music | 12 APM tracks, crossfaded. Rain/night moods. **rc1: rush hour switches to "Pizzicato Spritz" / "Playful Pirouettes" (existing tracks, now tagged `mood = "upbeat"`)** | AudioController |
| Ambience | birds/wind, café murmur, rain on window | AudioController.setAmbience |
| Volume controls | Music / Effects / Ambience sliders, saved in `settings` | Settings |

Gaps, left on purpose: hiring and expansion share the desk bell, and there's no separate "staff waves" sound.
Both would need new licensed IDs, picked and listened to by the owner. No IDs were invented.

## Audio — 41 sounds from Roblox's licensed library (24 picked 2026-12-04, 17 added 2026-12-20 for 0.6.0)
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
| Sfx.milk_pour | milk / creamer mix-ins | [9117865022](https://create.roblox.com/store/asset/9117865022) Pour Milk Various Pours 1 | 0.2–1.5 s | 1.6 |
| Sfx.syrup_drip | syrups & sauces (streak style) | [9120510291](https://create.roblox.com/store/asset/9120510291) Water Drip Cu Single Drips 11 | whole | 2.5 |
| Sfx.plop | fruit layers, jellies | [9120544295](https://create.roblox.com/store/asset/9120544295) Water Drips Water Plops Into Plastic Tray 1 | whole | 2.2 |
| Sfx.foam | cheese foam / cream | [9120667917](https://create.roblox.com/store/asset/9120667917) Whip Cream 3 | 0.2–1.4 s | 0.22 |
| Sfx.door_chime | a new customer walks in | [9119081659](https://create.roblox.com/store/asset/9119081659) Shop Door Bell Small Ceramic Teapot 1 | 0.1–2.7 s | 0.45 |
| Sfx.tip_coins | a tip on top of the price | [9113726620](https://create.roblox.com/store/asset/9113726620) Cash Drop 7 | whole | 0.2 |
| Sfx.book_open | recipe book opens | [9118835414](https://create.roblox.com/store/asset/9118835414) Scrapbook Open And Turn Pages 2 | from 0.25 s | 0.6 |
| Sfx.furniture_place | (reserved for furniture placement) | [9119912427](https://create.roblox.com/store/asset/9119912427) Table Impact Drop Leg On Wood Table 1 | whole | 0.25 |
| Sfx.mastery | mastery tier / collection complete | [1841499238](https://create.roblox.com/store/asset/1841499238) Shimmer Sting (APMOfficial) | 0–4 s | 0.3 |
| Sfx.recipe_learned | buy a recipe | [9045488605](https://create.roblox.com/store/asset/9045488605) Lullaby (sting c) (APMOfficial) | 0–3 s | 0.5 |

### Music (shop playlist, shuffled, no immediate repeats, 2 s crossfade) — APMOfficial
When it rains, 60% of picks swap to a `rain`-mood track; at night, to a `night`-mood track.
| Asset | Title | Album | Volume |
|---|---|---|---|
| [9046598930](https://create.roblox.com/store/asset/9046598930) | Watching the Garden Grow (a) | Warm and Whimsical | 0.37 |
| [9047104336](https://create.roblox.com/store/asset/9047104336) | Sunday In Bed | LOFI HIP HOP | 0.19 |
| [9046599262](https://create.roblox.com/store/asset/9046599262) | Pizzicato Spritz (a) | Warm and Whimsical | 0.4 |
| [9046864489](https://create.roblox.com/store/asset/9046864489) | Violet Clouds | LoFi Chill | 0.26 |
| [9046598523](https://create.roblox.com/store/asset/9046598523) | Playful Pirouettes (a) | Warm and Whimsical | 0.49 |
| [9047105702](https://create.roblox.com/store/asset/9047105702) | Light Dreamer | LOFI HIP HOP | 0.22 |
| [9046862941](https://create.roblox.com/store/asset/9046862941) | Sunset Chill (Bed Version) | LoFi Chill | 0.25 |
| [9046863235](https://create.roblox.com/store/asset/9046863235) | Mellow Mind (Bed Version) | LoFi Chill | 0.26 |
| [9046865270](https://create.roblox.com/store/asset/9046865270) | Glowing Light (Bed Version) | LoFi Chill | 0.23 |
| [9046884738](https://create.roblox.com/store/asset/9046884738) | Gentle Kindness - Piano Only (mood: piano) | — | 0.34 |
| [9046644321](https://create.roblox.com/store/asset/9046644321) | Solo Piano - Gentle Rain - Remastered (mood: rain) | — | 0.9 |
| [1843270336](https://create.roblox.com/store/asset/1843270336) | Jazz cafe (mood: night) | — | 0.36 |

### Ambience — ProSoundEffects
| Key | Asset | Volume | Status |
|---|---|---|---|
| birds_wind | [9116971178](https://create.roblox.com/store/asset/9116971178) Morning Forest Birds 3 | 0.19 | dry daytime only |
| cafe_murmur | [9112754728](https://create.roblox.com/store/asset/9112754728) Cafe Crowd 1 | 0.16 | while a customer is in your café (replaces 9112862817, which was a louder restaurant bed) |
| rain_window | [9112856394](https://create.roblox.com/store/asset/9112856394) Rain On Window 1 | 0.55 | while it rains (replaces birds) |

Beds loop on the **Ambience** SoundGroup (its own Settings slider) and fade over 2.5 s (client `Atmosphere`).

Status: 41 / 41 slots filled · every file downloaded and measured as non-silent · creator verified
(ProSoundEffects 7462895450 / APMOfficial 7462718749) · **0 verified by ear** · in-game playback
**not tested** (no Roblox Studio in the build environment). Licence: Roblox licensed partner library,
free for use in Roblox experiences; nothing purchased.
