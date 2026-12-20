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
| B25 | Time the first minute with a kid (9–12) who hasn't played | Note the second they first look confused; whether they find Skip; whether they read the coach line | ☐ |
