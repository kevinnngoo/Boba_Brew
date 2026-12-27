# Testing: plan and results

Legend — **Automated** (runs code), **Static** (compile/syntax only), **Simulated** (mocked Roblox APIs),
**Studio** (real Roblox playtest). Never mark Studio items passed without actually running them.

## A. Automated / static / simulated — run `./scripts/test.sh`
| Check | Type | Result (2026-12-03) |
|---|---|---|
| All 46 .luau files compile (Luau VM via mlua) | Static | ✅ 0 errors |
| Unit tests: drink rules, scoring, recipe match, orders, serve, duplicate-serve prevention, remakes, discovery, purchases, themes, shop expansion, levels, rewards, data migration/sanitize/locks/receipts, rate limiter, config & theme-colour integrity, guide | Automated | ✅ 46/46 |
| Mutation check: removing the "consume drink before evaluate" line makes 2 tests fail | Automated | ✅ caught |
| Smoke: CupBuilder for all recipes; world build (6 shops, all stations/prompts); plot claim/release + distance ownership; all 9 NPCs; HUD/panel/menus init; every station × 7 drink states; all menus incl. Decorate; themes + Tier 2 patio on/off | Simulated | ✅ 12/12 |
| Roblox API validation inside the mock: every property read/write, method call and Enum item checked against the real API dump (~127k checks per run); unknown or read-only members fail | Simulated | ✅ 0 violations |
| Server end-to-end: real services + remotes with virtual time — join/claim, tutorial order, acting in another shop → too_far, bad arguments, full drink with minimum minigame times, serve pays once, spam-serve pays nothing, next customer arrives, shop purchase validation, theme + expansion → 2-customer line, patience leave with no penalty, settings/tutorial remotes, rate limit, leave frees plot | Simulated | ✅ 12/12 (found & fixed the "every order is a tutorial order" bug) |
| HUD layout: 9 device sizes (iPhone SE … 1920×1080) × HUD/station-open × 2 worst-case orders; asserts no overlaps between HUD elements, nothing under chat/thumbstick/jump zones, nothing off-screen | Simulated (estimated text heights) | ✅ 396 checks, 0 problems (found & fixed 13 overlaps on phones/small windows) |
| Mutation check: disabling the order-card line budget makes the layout test fail (25 problems) | Simulated | ✅ caught |
| Mutation check: invalid palette color in Menus is caught by smoke test | Simulated | ✅ caught |
| Economy simulation | Simulated | Ran — see ECONOMY.md (targets partly missed, documented) |
| Audio: each of 24 IDs confirmed from the licensed partner account, downloaded (public, non-silent), loudness measured; config test checks ids/volumes/windows; mock check: playlist cycles all 6 tracks, windowed effects start at their offset | Automated + simulated | ✅ — **not listened to** |
| Sign direction: shop sign faces arriving customers, menu board faces the barista (all 6 shops) | Simulated | ✅ (found & fixed: every shop sign and menu faced the wrong way) |
| Preview renders of the real world build (three.js, 7 views) — visual review of layout, colours, sign direction, occlusion | Simulated (approximate) | ✅ reviewed; found the sign bug and the fridge hiding the menu |
| Studio test tools: commands unit-tested; via the real remote in e2e (coins, level, wipe keeps session lock and data reference); no remote when not in Studio; UI shows only with the remote and wipe needs two taps | Automated + simulated | ✅ |
| First minute (0.4.0): welcome banner + fade, coins/⚙-only until first serve, coach line + "Step N of M", 8-step icon strip, Brewer "Wants this!" + dimming, first-serve dim + one button that waits, menu reveal, Upgrades goal bar/NEW! badge | Simulated | ✅ 1 smoke check (all assertions) |
| HUD layout pass 3: brand-new player (welcome banner) on 9 devices × HUD/station | Simulated (estimated text heights) | ✅ 538 checks total, 0 problems (found & fixed banner under thumbstick and chat) |
| Compact Brewer sheet + guide trail/ring (0.4.1) | Simulated | ✅ 2 smoke checks; layout 722 checks, 0 problems (HUD / compact Brewer / full panel × 9 devices × 3 passes) |
| Real Rojo 7.4.4 build of default.project.json | Build | ✅ builds; 1 Script, 1 LocalScript, 34 ModuleScripts in the expected services |
| 0.5.0 catalog: 6/8/8 recipes + 6 signature; every recipe uses real ingredients unlocked no later than itself; no two recipes share an ingredient set; **every recipe is built and served for 3 stars** | Automated | ✅ |
| 0.5.0 rules: mastery tiers + one-time reward + bonus; perfect streak start/cap/reset (non-perfect and remake); daily special deterministic, varies by day, sticks for the day, never secret, pays coins + XP, never on the first drink, ordered more often; collection pays once; personal best time | Automated | ✅ 64/64 unit tests total |
| 0.5.0 UI: recipe book sections/mastery/best time/special star, version label in Settings, special on the order ticket, bonus line on the result card, milestone toasts; chalkboard caps at 16 cells with special first and "+N more" | Simulated | ✅ smoke 21/21 |
| Palette contrast: Ink/InkSoft/BrownSugar ≥ 4.5:1 on Cream and CreamLight (two tokens darkened to pass) | Automated | ✅ |
| Playtest fixes (0.4.2): marker/ring at the kettle's real top/base in all 6 shops; order card AlwaysOnTop, ≤4 studs up, names the drink; menu board rows fit for all recipes (2 columns); 8 steps on one row; coins/confetti/hearts appear and clean up | Simulated | ✅ smoke 19/19 |
| **0.6.0** rules: day/night clock mapping, night share ≤ 30 %, rain windows deterministic + fade; furniture catalog (25–40 items, all themes/categories, every item fits in every rotation), grid snap/rotation, zone/seat/door/path/overlap/rug rules, storage, save sanitizing, café name rules; Recipe Lab results (secret once, known, learnable without a free unlock, too-early, close with nudge and no answer, never changes the drink) | Automated | ✅ 83/83 unit tests total (2026-12-20) |
| 0.6.0 UI (mock): fruit chunks, three SoundGroups + ambience beds, StyleSfx→Sfx mapping, ambience slider; rain particles / beds / music mood / door chime; Decorate tabs, category grid, place flow (ghost legal start, red on the path, snapped send, pick up → store), finishes, name box + idea; Lab button hidden in the tutorial, a message for every result | Simulated | ✅ smoke 25/25 |
| 0.6.0 server e2e: lighting, lamp night boost, window glow by night only, Studio rain/night toggles; decorating via the real remote (starter pieces, path/seat/door/zone/overlap refusals, buy with level + coins, move/rotate/store, floor finish + reset, apron, filtered name on the sign, filtered/unavailable names refused, rename cooldown, rate limit, furniture cleared when the owner leaves); Recipe Lab only at the shaker bench, secret discovered once, drink untouched | Simulated | ✅ e2e 17/17 |
| 0.6.0 layout: decor bar on 9 devices clear of the thumbstick, jump button, chat, stats and menu (found and fixed: first version sat under the thumbstick and over the menu row) | Simulated (estimated sizes) | ✅ 836 checks, 0 problems |
| Audio manifest: every ID in Config/Audio.luau is listed in AUDIO_ASSETS.md (test.sh step) | Automated | ✅ 41/41 |
| Preview renders of the decorated yard, window corner and Recipe Lab bench (real WorldService + FurnitureLogic on the mock, three.js) | Simulated (approximate) | ✅ reviewed: [8](preview/8_decorated_yard.jpg), [9](preview/9_window_corner_inside.jpg), [10](preview/10_recipe_lab_bench.jpg); noticed yard pieces past the patio sit on the shared street (KNOWN_ISSUES) |
| **0.7.0** staff rules: three roles gated by tier + level, hire charges once, junk ids refused, save sanitizer, Cashier patience/tip only while working (stacks with Comfy Stools), Server seat tip, helper orders starter-only with negative ids and never touch the player's order, helper pays a share with no XP/served stats, nothing when not hired or below its tier, anti-AFK window, helper cup matches its recipe; Tier 3 expansion | Automated | ✅ 95/95 unit tests total |
| 0.7.0 server e2e: hire before Tier 2 → "tier"; Cashier/Server/Junior Barista NPCs spawn with name aprons; Tier 3 café built; idle owner → no helper drinks; one cup action → Bao serves the 2nd guest a starter drink (coins, no XP); the guest sits and Theo's seat tip arrives; idle again → no new helper drinks; Studio "staff" tool; staff removed when the owner leaves | Simulated | ✅ e2e 19/19 |
| 0.7.0 UI: Staff cards show tier lock / level lock / Hire / On shift; helper toast; seat-tip toast throttle | Simulated | ✅ smoke 26/26 |
| 0.7.0 preview renders: [Boba Café front](preview/11_boba_cafe_tier3.jpg), [pickup window](preview/12_pickup_window.jpg) | Simulated (approximate) | ✅ reviewed (found and fixed: register hid the cashier's face, pickup sign covered the barista's head, sign poles built as flat discs) |
| **0.7.0-rc1** rules: staff routes on paths for all 8 seats, lane blocks furniture, staffWork counting + sanitize; 12-customer catalog integrity; journal levels / rewards once / gift at cap → coins / hint gifts / unknown ids / sanitize; Regular favourites + loyalty tip; VIP level gate + ~1/30 rate; guest picking never duplicates; rush/VIP/loyalty coins in rewards; event clock counts active play only, never in tutorial or below Lv2, ends on time, tier mods, disabled designs never picked | Automated | ✅ 114/114 unit tests total (2026-12-25) |
| 0.7.0-rc1 server e2e: Theo's walk sampled every 0.5 s stays within 1 stud of a path; watchdog returns a displaced Theo; Bao never helps an owner who is away or idle; journal met/served on first serve and for Bao's guests; Best Friends reward + title + photo saved and pushed, re-serve pays nothing; rush hour does not count away time, starts after active play, bonus coins on a serve, end summary, mods cleared; leaderboard lists players | Simulated | ✅ e2e 22/22 |
| 0.7.0-rc1 UI: journal cards for all 12 guests, silhouettes, Regular frame, counts, next reward; Regular's tip in the Recipe Book; journal toasts; rush banner + countdown in the coach slot, start/end toasts, upbeat music mood on and off, tutorial coach wins; 8 shops + plaza prompts for 4 menus | Simulated | ✅ smoke 28/28 |
| 0.7.0-rc1 layout: 5-button menu row (Journal added) on 9 devices | Simulated | ✅ 836 checks, 0 problems |
| 0.7.0-rc1 economy sim with journal + rush | Simulated | ✅ ran; see [ECONOMY_VALIDATION.md](ECONOMY_VALIDATION.md) |
| 0.7.0-rc1 preview renders (17 views incl. plaza, boards, stage, seating) | Simulated (approximate) | ✅ reviewed (found and fixed: overlapping board titles; a lantern blocking plaza shots) |
| 0.7.1 Cozy rating rules: points, variety, copy limits, sets need different pieces, paint/theme, levels and perks, hints, remarks, cozy tip on 2-3 stars only, old saves get outside finishes | Automated | ✅ 125/125 unit tests total |
| 0.7.1 e2e: outside paint recolours accent parts and the roof; decorating levels up the Cozy rating with fx; tip and remarks wired; plaza lists Coziest Cafés. UI: Cozy card, hint texts, Paint tab with 5 rows, goal bar points at expansion | Simulated | ✅ e2e 23/23, smoke 28/28 |
| 0.7.1 bot playtest: 4 bots × 90 virtual minutes (brew, serve, buy, decorate, wander) | Simulated | ✅ 0 errors, 0 anomalies; no instance leak (late growth = furniture + menu rows). See docs/bot_playtest_output.txt |
| 0.7.2 menu choice + cup designs: menu defaults, on/off, minimum, unknown ids, orders and special only from the menu, never empty, Focused XP, favourite tip; cup catalog, save sanitizing, Best Friends cup gift once, cup Cozy points | Automated | ✅ 135/135 unit tests total |
| 0.7.2 e2e through the remotes: menuOff/menuOn + min, orders follow the menu; cupbuy gift-only/owned/bad ids, buying equips, held/carried cup design, sleeve ≤ 9 parts. UI: menu card + toggles, Cups tab (buy/use/lock/gift), previews wear the cup | Simulated | ✅ e2e 24/24, smoke 28/28 |
| **0.7.0-rc1 Phase 1 Studio verification** | Studio | ❌ **Blocked** — no Studio, Studio MCP or attached computer in this environment. Nothing claimed. |
| **30-minute fresh-session playtest** (brief, phase 11) | Studio | ❌ **Not run** — no Roblox Studio in this environment. See B52. |
| Type checking (luau-analyze strict) | Static | ❌ Not run — tool unavailable in this environment |

The mock validates API names/types but **not** rendering, physics, replication, DataStores, real text metrics or input.

## B. Studio playtests (owner runs these; record results here)
The owner playtested 0.4.1 and sent screenshots. The fixes are in 0.4.2, but no row below has been signed off yet.
| # | Scenario | Expected | Result |
|---|---|---|---|
| B1 | Play solo: spawn | Inside own shop behind counter, sign shows your name | ☐ |
| B2 | First customer | Walks to counter ≤ ~15 s, bubble readable, coach says go to Brewer | ☐ |
| B3 | Full Classic Milk Tea | Every station works; cup preview animates; held cup visible; serve → 3★ possible | ☐ |
| B4 | Wrong drink | Gentle remake message, no coin loss, order stays | ☐ |
| B5 | Remove ingredient / Start over | Works, preview updates | ☐ |
| B6 | Walk away mid-panel | Panel closes; steep resumes when reopened | ☐ |
| B7 | Recipe book / upgrades / settings | Open/close, buy tip jar, learn matcha at Lv2, volumes persist | ☐ |
| B8 | Cosmetic upgrades | Fairy lights / flower boxes appear in shop | ☐ |
| B9 | Secret recipe | Milk+Strawberry+Cloud Foam (no tea) sealed at Lv2 → discovery toast +60 | ☐ |
| B10 | Tutorial skip & resume | Skip persists; leave mid-tutorial and rejoin → restarts cleanly | ☐ |
| B11 | Save/rejoin (API access ON) | Coins/xp/recipes/upgrades persist | ☐ |
| B12 | 2–6 clients | Each gets own shop; can walk into others; prompts disabled there | ☐ |
| B13 | Exploit: fire Act from another shop | Server returns too_far | ☐ |
| B14 | Spam serve | Coins granted once per drink | ☐ |
| B15 | Device emulator: iPhone SE/14 landscape, iPad | No overlap with top bar, chat, thumbstick, jump; buttons tappable | ☐ |
| B16 | Shutdown during play | BindToClose saves | ☐ |
| B17 | Output window | No errors/warnings beyond documented ones | ☐ |
| B18 | MicroProfiler on mobile emulation | Stable frame rate with 6 shops + 6 NPCs | ☐ |
| B19 | Buy Tier 2 (give coins via command bar) | Patio appears, 2 customers queue, served ones sit on the patio | ☐ |
| B20 | Decorate: buy & switch themes | Shop recolours, persists after rejoin; other players see it | ☐ |
| B21 | Real phone: open a station | Thumbstick/jump hide, come back on ✕; nothing overlaps | ☐ |
| B23 | Audio: play a full drink with sound on | Every action has a sound, nothing harsh or too loud, music changes track after one ends | ☐ |
| B22 | Desktop small window with chat open + station | Panel sits below/beside chat | ☐ |
| B24 | Brand-new save (Settings → 🧪 Wipe my save, rejoin), phone: first 60 s | Banner names your stand and fades; only 🪙 and ⚙ show; coach line is readable in one glance; gold pill marker over the Brewer; Black Tea is gold with "Wants this!"; first serve dims the world and waits for "Next customer"; then menu pops in and 🛠 shows a goal bar | ☐ |
| B26 | First drink: follow the floor trail from the counter to the Brewer, then the Fridge | Dots are visible on the floor (not floating/buried), lead the right way, vanish when you arrive; ring circles the station | ☐ |
| B27 | Brewer on a phone (Device emulator, iPhone SE) | Compact sheet; you can see the shop above it; tea tiles readable; HOLD easy to press with a thumb | ☐ |
| B28 | After 0.4.2: marker sits directly above the kettle; order card readable from behind the counter; lighting no longer glaring (try a phone too) | Owner noted the 0.4.1 marker bug, the awkward order card and very bright saturation | ☐ |
| B29 | Serve the first drink | Confetti, coins fly into the coin pill, hearts over the customer; feels rewarding, not noisy | ☐ |
| B30 | 0.5.0: open 📖 Recipe Book | Four sections (Starter / Intermediate / Advanced / Signature) scroll smoothly on a phone; cards show stars, "Made · Perfect", mastery progress, ⏱ best time | ☐ |
| B31 | 0.5.0: serve today's special (⭐ on the chalkboard and ticket) | Ticket says "today's special"; result card shows "⭐ Special +N"; chalkboard lists the special first, in gold | ☐ |
| B32 | 0.5.0: three perfect cups in a row | "🔥 Perfect streak!" toast after the result card (not on top of it); the next perfect cup shows "Streak x4"; a 2-star cup resets it | ☐ |
| B33 | 0.5.0: Settings | "Version 0.5.0 (dev)" under the tagline | ☐ |
| B34 | 0.5.0: new advanced ingredients look right in the cup (oat/coconut milk layer on top, crystal boba, cheese foam, golden pearls) | Colors readable, nothing invisible against the cup | ☐ |
| B35 | 0.6.0: make a strawberry and a mango drink | Fruit pieces float inside; milk swirls into tea; syrup drips down the side; a splash ring on each pour; nothing pokes through the cup | ☐ |
| B36 | 0.6.0: shake and seal | Cup hides in the shaker, pops out; sealer plate presses down; the finished cup spins once; nothing is left floating afterwards | ☐ |
| B37 | 0.6.0: serve | Served cup shows on the result card; coins + tip sound; seated customer sips 2–3 times then leaves | ☐ |
| B38 | 0.6.0: **listen** to everything for one full drink | Milk/syrup/topping/foam sounds differ and fit; nothing harsh; door chime when a customer arrives | ☐ |
| B39 | 0.6.0: Settings → three sliders (Music / Effects / Ambience) | Each changes only its own group; values persist after rejoin | ☐ |
| B40 | 0.6.0: music for 10 minutes | Tracks crossfade (no hard cuts, no silence gaps); no vocals | ☐ |
| B41 | 0.6.0: Studio test tools → Rain on | Rain streaks fall around you (not sparkles), rain bed fades in, birds fade out; sky dims. Reduced motion → lighter rain | ☐ |
| B42 | 0.6.0: Studio test tools → Day/night | Night: lamps brighter, café windows glow warm, jazz/piano more likely next; day restores glass windows | ☐ |
| B43 | 0.6.0: Decorate → Furniture → place the starter fern | Ghost follows the mouse / your tap, green in the yard, red on the queue line; ✓ Place works; piece appears for other players too | ☐ |
| B44 | 0.6.0: buy a table, turn it, move it, store it | Coins drop once; turn works with ⟳ and R; tap a placed piece to pick it up; Store returns it to storage | ☐ |
| B45 | 0.6.0: try to block things | Can't place on the queue line, seats, side doors or behind the counter; customers still walk to seats freely | ☐ |
| B46 | 0.6.0: decorating on a phone (emulator + real phone if possible) | Decor bar top-left is readable and tappable; thumbstick still lets you walk; taps on the ground move the ghost | ☐ |
| B47 | 0.6.0: Floors & walls + apron | Floor/wall change instantly and survive rejoin; apron sits on the torso (R15 and R6) | ☐ |
| B48 | 0.6.0: name the café (published test place, real filter) | A normal name shows on the sign for everyone; a rude word is refused; rejoin re-filters and keeps it | ☐ |
| B49 | 0.6.0: rejoin after decorating | Every piece, finish and name comes back exactly | ☐ |
| B50 | 0.6.0: Recipe Lab at the shaker bench | 🧪 button after the tutorial; a classic milk tea says "you already know it"; milk + strawberry + cloud foam at Lv 2 discovers Strawberry Dream once (+60) with confetti; a near miss gives "2 of 3 right" + a nudge | ☐ |
| B51 | 0.6.0: performance (MicroProfiler, phone emulation) with every café furnished to 40 pieces + rain at night | Stable frame rate; note FPS / memory in PERFORMANCE.md | ☐ |
| B53 | 0.7.0: Studio test tools → "Tier 3 + all staff" | Mika beside the register, Bao behind the pickup window, Theo on the patio; faces toward the street; name on each apron; nobody floats or sinks into the floor | ☐ |
| B54 | 0.7.0: let a guest order with Mika hired | Mika says a greeting a moment after the guest's own line; the two speech bubbles don't overlap badly | ☐ |
| B55 | 0.7.0: keep making drinks with a 3-guest line | Bao walks the **second** guest to the pickup mat, the line closes up, ~30 s later the guest gets a cup, says thanks and sits; "Bao made a …" toast; coins go up a little | ☐ |
| B56 | 0.7.0: stop playing for 2 minutes (stand still) | Bao finishes any drink in progress, then waits; no new helper drinks while you idle | ☐ |
| B57 | 0.7.0: a seated guest finishes | Theo walks out around the line to the table, says goodbye, walks back; seat-tip toast no more than every 25 s | ☐ |
| B58 | 0.7.0: Upgrades → Staff on a phone | Cards readable; lock text fits; Hire works; toast names the new staff member | ☐ |
| B59 | rc1: fresh save, first 15 min (FRIENDS_PLAYTEST.md) | Journal fills; first rush around min 5–8 feels exciting, not stressful | ☐ |
| B60 | rc1: Theo with furniture on the patio | Walks the lane around furniture, never through it; returns to his post | ☐ |
| B61 | rc1: staff look and animation | Aprons/badges readable; wave and shake look right on R15 and R6 viewers | ☐ |
| B62 | rc1: Bao anti-AFK | No help while standing in the plaza or idle for 2 min; help resumes after any activity | ☐ |
| B63 | rc1: Journal on a phone | Portraits, hearts, next reward readable; scrolls smoothly | ☐ |
| B64 | rc1: Regular gift | 8th serve of one guest → gift toast; furniture in storage or 💌 tip in Recipe Book | ☐ |
| B65 | rc1: VIP | Gold bubble, "👑 VIP +N" on the result card | ☐ |
| B66 | rc1: rush hour audio | Upbeat track starts, desk bell, normal playlist after; volumes sensible | ☐ |
| B67 | rc1: rush hour UI | Banner countdown, more guests, "⚡ Rush +N", end summary; nothing overlaps on phones | ☐ |
| B68 | rc1: 8 players | Everyone gets a café; 9th gets the "village is full" message | ☐ |
| B69 | rc1: plaza buildings | Each prompt opens the right menu; Ingredient Market readable | ☐ |
| B70 | rc1: specials board + leaderboard | Board shows your own special; leaderboard updates within 15 s | ☐ |
| B71 | rc1: save/rejoin | Journal, titles, hints, staff work counters persist | ☐ |
| B72 | rc1: performance, 8 players, rush + all staff + rain at night | Frame rate stable on phone emulation; note in PERFORMANCE.md | ☐ |
| B73 | rc1: Output window during all of the above | No errors | ☐ |
| B74 | rc1: kid tester (9–12) | Finds the Journal and understands Regulars without help | ☐ |
| B75 | 0.7.1: Cozy card in Decorate | Rating, perks, progress bar and hint readable on a phone; updates right after placing | ☐ |
| B76 | 0.7.1: Cozy level-up | Toast + confetti; guests occasionally comment on decor; bubble readable | ☐ |
| B77 | 0.7.1: Outside paint | Awning, umbrellas, posts and roof change colour for you AND for a second player | ☐ |
| B78 | 0.7.1: Coziest Cafés board | Second list fills in within 15 s of decorating | ☐ |
| B79 | 0.7.1: goal bar | After reaching level 3 the Upgrades bar tracks the expansion cost | ☐ |
| B80 | 0.7.2: Recipe Book menu toggles | Toggling is instant; chalkboard updates; can't go below 3; text readable on a phone | ☐ |
| B81 | 0.7.2: favourite guests | "you have my favourite" bubble appears sometimes; +2 tip on the result card | ☐ |
| B82 | 0.7.2: Cups tab | 12 cards fit on a phone; buy/use work; gift cups say who gives them | ☐ |
| B83 | 0.7.2: cup sleeve in 3D | Sleeve hugs the cup in hand, in previews and on guests' carried cups; pattern visible, not z-fighting | ☐ |
| B52 | 0.6.0: **30-minute fresh session** (wipe save, play 30 min, note times) | First drink, first purchase, first furniture placed, first secret found; anything confusing or boring; any errors in Output | ☐ |
| B25 | Time the first minute with a kid (9–12) who hasn't played | Note the second they first look confused; whether they find Skip; whether they read the coach line | ☐ |
