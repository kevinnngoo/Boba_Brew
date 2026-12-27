# Spec status: Boba Barista Simulator

Status of every section of the "Boba Barista Simulator: Complete Roblox Game Development Specification"
(received 2026-12-20) and the v0.6.0 brief against this repository. Last updated for **0.7.2 (dev)**. It is updated with each milestone.

**Decision: evolve, don't restart.** The spec describes the game this repo already builds (Boba Brew
Simulator), at a larger scope. Restarting would throw away a working, tested vertical slice, and the spec
itself says "adjust if the existing project conventions provide a better approach". So:
- The game is now **Boba Barista Simulator** and the town is **Boba Bay** (`src/shared/Config/Version.luau`).
- Folder, repo (`Boba_Brew`) and DataStore names (`BobaBrew_*_v1`) stay. Renaming the DataStore would orphan saves.
- The spec's suggested folder tree (`RecipeCatalog`, `UIController`, ...) maps onto the existing modules
  (`Config/Recipes`, `Controllers/HUD`, ...). See [ARCHITECTURE.md](ARCHITECTURE.md).

**Legend:** ✅ built and covered by automated tests · 🟡 partly built · ⏳ not started ·
🧪 needs a real Studio playtest (automated tests do not prove anything renders, sounds or feels right).

**Verification limits in this environment:** there is no Roblox Studio here, so the spec's "conduct a real
Studio playtest" steps can only be done by the owner. The owner playtested 0.4.1 and their feedback was fixed in 0.4.2.
Everything since (0.4.2, 0.5.0, 0.6.0) is verified only by the headless suite (`./scripts/test.sh`).

| § | Area | Status | Notes / what's missing |
|---|---|---|---|
| 1–3 | Role, vision, pillars | ✅ | Pillar A (drink making) is the focus so far; B–E are partial (see below). |
| 4 | Core loop | ✅ 🧪 | Cup → tea (steep minigame) → milk/flavor → toppings → ice/sweet → shake minigame → seal → serve. The server grades the drink and pays coins + XP. |
| 5 | World: Boba Bay | ✅ 🧪 | Plaza, fountain, benches, lanterns, cherry trees, stream and bridge. **0.6.0: a 20-minute day/night cycle, gentle rain (about 25% of the time, the same on every server), night lamps, warm windows, rain particles.** **0.7.0-rc1: 8 plots; Ingredient Market, Recipe Library, Furniture Showroom, Equipment Store (prompts open menus), daily specials chalkboard, server-local leaderboard, festival stage ("coming soon"), outdoor seating.** |
| 6 | Drink stations | ✅ 🧪 | Brewer, Mix-ins, Toppings, Ice & Sugar, Shake & Seal, Counter. **0.6.0 feel:** fruit pieces, milk swirl, syrup drips, splash rings, shaker shell, sealer press, presentation spin, served cup on the result card. Still no blender or separate straw step (deliberately short; see brief: "no lengthy animations"). |
| 6 | Order accuracy | ✅ | Recipe, toppings, cup, ice, sweetness and quality. A minor miss lowers stars; it never fails the order. A "remake" costs nothing and lists what was missing or extra. Service time feeds personal bests but doesn't lower rewards yet (deliberately kind to beginners). |
| 7 | Recipes | ✅ | **22 regular recipes (6 starter / 8 intermediate / 8 advanced), matching the spec's names, plus 6 signature secrets** (Strawberry Dream, Golden Mango, Midnight Taro, Moonlight Matcha, Sunset Pearl, Cloud Nine). See [RECIPE_CATALOG.md](RECIPE_CATALOG.md). |
| 7 | Recipe book | ✅ 🧪 | Sections by tier, portraits, ingredients, unlock requirements, silhouettes and hints for secrets, stars, times served, perfect count, **mastery progress, personal-best time, daily special**, and collection rewards with titles. |
| 8 | Ingredients | 🟡 | All 6 teas, 12 milks/flavors and 11 toppings from the spec, plus honey, caramel, sakura, cloud foam and rainbow jelly. They unlock by level. **No inventory or market yet**: ingredients are unlimited once unlocked (see the ECONOMY decision below). |
| 9 | Customers | ✅ 🧪 | **12 original guests** (students, office, tourist, tea enthusiasts, neighbours, foodie, fashionista, rare VIP) with bios, favourites and Regular greetings. **Journal** with portraits, met/served, familiarity levels and one-time rewards (coins, furniture gifts, secret-recipe tips, titles, photos). Regulars and the VIP change orders and rewards. |
| 10 | Café tiers | 🟡 | Tier 1 Stand, Tier 2 Neighborhood Shop, **Tier 3 Boba Café** (third queue slot, pickup window). Tiers 4–5 not built. |
| 11 | Equipment | 🟡 | 6 upgrades (tip jar, kettle, shaker, stools, lights, flower boxes). Kettle and shaker widen the minigame zones. No visual equipment transformations, ice machine, refrigerator or terminal. |
| 12 | Employees | ✅ 🧪 | Cashier, Server and Junior Barista: no wages, furniture-proof lanes, watchdog, anti-AFK rule. Mastery is designed only ([EMPLOYEES.md](EMPLOYEES.md)). |
| 13 | Customization | ✅ 🧪 | **0.6.0:** 34 furniture pieces (6 themes × 8 categories, freely mixed), grid placement with turn/move/store and a green/red preview, server-validated against zones, seats, doors and customer walk lines; storage; 40 per café; floor and wall finishes; apron colours; **café name filtered by Roblox TextService**; all saved. 8 shop themes as before. **0.7.1: Cozy rating (tips + patience from decor variety, sets, paint), outside paint (awning/trim, roof), Coziest Cafés board, guest remarks.** **0.7.2: 12 cup designs (7 to buy, 4 journal gifts) shown on every cup.** |
| 14 | Reputation | 🟡 | Reputation goes up on perfect drinks and is shown on the HUD, but it unlocks nothing yet and gives no improvement suggestions. |
| 15 | Mastery and progression | 🟡 | Barista level (15 levels). **Per-recipe mastery** (Bronze 5 / Silver 15 / Gold 40 serves: one-time coins plus a +5/10/15% bonus on that drink) and **collections** (one title per book section) are new in 0.5.0. No café level separate from tiers, and no prestige (by design until the core loop is proven). |
| 16 | Active play | 🟡 | **Daily special** (+50% coins and XP, ordered more often, starred on the chalkboard) and **perfect streak** (3+ perfect cups in a row: +10% per cup, up to +50%) are new in 0.5.0. **Rush hour (0.7.0-rc1)** on a modular event framework. Signature orders, catering, deliveries and the barista challenge are not built (designed as disabled events). |
| 17 | Multiplayer and social | 🟡 | Visitors can walk into any café; only the owner can use its stations. **Server-local leaderboard (0.7.0-rc1).** No player orders, co-op, showcase, global leaderboards, emotes or photo spots. |
| 18 | Seasonal | ⏳ | Content is data-driven, so seasons can be config, but there is no season scheduler yet. |
| 19 | Audio | ✅ 🧪 | **41** licensed sounds. Music / Effects / **Ambience** SoundGroups with saved sliders; 12-track crossfading playlist with rain/night moods; ambience beds; door chime; per-ingredient pour sounds; spam guard. **Nobody has listened to them yet.** See [AUDIO_ASSETS.md](AUDIO_ASSETS.md). |
| 20 | Animation and feel | 🟡 🧪 | Cup building tweens, splash, swirl, drips, shaker shell, sealer press, presentation spin, flying coins, confetti, hearts, sipping customers. Reduced motion is respected. |
| 21 | UI and art | ✅ 🧪 | Figma design system and first-minute flow, pastel tokens and progressive disclosure. Layout is tested on 9 phone and tablet sizes, avoiding chat, the thumbstick and the jump button. See [ART_DIRECTION.md](ART_DIRECTION.md). |
| 22 | Onboarding | ✅ 🧪 | Welcome banner, coach chip, floor trail and ring, scripted first order, first-serve celebration, then the upgrade goal bar and a NEW badge. Skip is in Settings. The spec's step 7 (first purchase) lands at about 4 min and step 8 (second recipe) at about 4.6 min in the average sim. |
| 23 | Economy | ✅ | Formulas and simulation results are in [ECONOMY.md](ECONOMY.md). One currency (coins) plus XP. Targets are compared there; profiles are assumptions until real analytics exist. |
| 24 | Monetization | 🟡 | Server receipt processing is idempotent. **`FeatureFlags.Monetization = false`, with no product IDs**, until the owner approves. No passes are created. See [MONETIZATION.md](MONETIZATION.md). |
| 25 | Data | ✅ | Versioned schema with migrations and sanitizing, session lock, retries, refusal to overwrite after a failed load. **Furniture, finishes and café name persist; saved furniture is re-validated on every join.** |
| 26 | Architecture | ✅ | Pure rules in `src/shared/Logic`, thin services, data-driven config, feature flags, Rojo and Git. |
| 27 | Security | ✅ | See [SECURITY.md](SECURITY.md). |
| 28 | Performance | 🟡 🧪 | Counts only (mock): **1,514 parts for the town with 8 cafés and the plaza**, + up to 280 parts per fully furnished café. FPS, memory and heartbeat need Studio. See [PERFORMANCE.md](PERFORMANCE.md). |
| 29 | Analytics | 🟡 | Funnel steps 1–7, served, remake, level, discovery, mastery, collection, purchase. No session-length or returning-player events yet. |
| 30 | Dev tools | 🟡 | Studio-only panel: coins, level up, skip/replay tutorial, wipe save, rain on/off, day/night, **Tier 3 + all staff, start rush hour**. The remote doesn't exist outside Studio. |
| 31–33 | Phases and playtests | 🟡 | Phase 1 vertical slice: done and playtested by the owner (0.4.1). Phase 2: mostly done (recipes, book, mastery, upgrades, personalities; plots 6/8). Phases 3–6: see the table. No friends playtest yet ([PLAYTEST_GUIDE.md](PLAYTEST_GUIDE.md) is ready). |
| 34 | Marketing | ⏳ | Not started. It needs real screenshots from Studio. |
| 36 | Deliverables | 🟡 | All listed docs exist. `RELEASE_MANIFEST.json` is generated by `scripts/release_manifest.py`. The `.rbxlx` is built by Rojo on demand and not committed (binary build artifact). |

## Design decision: no ingredient stock yet (§8, §23)

The spec's example economy has ingredient costs ($5–12 per drink). Adding stock now would put a
"you ran out of milk" failure into the first minutes. Our target players are 9–12, and the spec itself warns
against tedious micromanagement. Plan: introduce stock with the **Tier 2 → 3** step as *bulk deliveries*
(collected at the plaza market, §16 "ingredient delivery"). Starter ingredients stay free and unlimited
forever, so nobody can get stuck.

## Milestone plan (priority order)

| Milestone | Scope | Why this order |
|---|---|---|
| 0.5.0 |  Spec catalog (22 + 6 recipes, spec ingredients), recipe mastery, collections, daily special, perfect streak, personal bests, version in Settings, manifest, spec docs | Pillars A/D. Gives players goals at 5 / 15 / 30 min without new systems. |
| 0.6.0 | Drink-prep feel, full audio (3 groups, ambience, moods), day/night + rain, café decorating + naming, Recipe Lab | Owner's v0.6.0 brief, in its priority order. |
| **0.7.0-rc1** | ✅ Employees + Tier 3, staff polish; 12 customers, journal, regulars, VIP; rush hour + event framework; 8 plots + plaza buildings (code + tests, **not playtested**) | Owner roadmap: employees / customers / management. Friends playtest next. |
| 0.8.0 | Multiplayer: visits, sitting and ordering at friends' cafés, showcases, leaderboards, catering (anti-alt-farming, no stealing/PvP) | Owner roadmap. |
| 0.9.0 | Friends playtest (PLAYTEST_GUIDE) and fixes | Owner roadmap. |
| 1.0.0 | Launch (only with the owner's approval to publish) | Owner roadmap. |
| Later | Seasons, prestige, Tiers 4–5, monetization (only with owner approval) | Only after real playtests show the loop is fun. |

## v0.7.0-rc1 brief: phase by phase

| Phase | Status | Notes |
|---|---|---|
| 1 Studio verification | ❌ | **Blocked:** no Roblox Studio, no Studio MCP tool and no attached computer in this environment (checked: `list_computer_folders` is empty; no Studio tool found). No manual test is claimed. The owner's checklist is [FRIENDS_PLAYTEST.md](FRIENDS_PLAYTEST.md). To let an agent drive Studio, run a session on the computer that has Studio (Claude desktop, or `claude remote-control`). |
| 2 Employees | ✅ 🧪 | Mika, Theo and Bao kept. Looks, animations, furniture-proof lanes, watchdog, speech turn-taking, activity-rule evaluation and rework, mastery designed only, no wages. See EMPLOYEES.md. |
| 3 Customers + journal | ✅ 🧪 | 12 guests (8–12 asked). Journal with every requested field and reward type (coins, furniture, titles, photos, recipe hints). "Cup designs" as a reward is not built (no cup design system yet). Persistent and sanitized; rewards are granted only once. |
| 4 Rush hour + framework | ✅ 🧪 | Tier-scaled, staff help faster, clear banner, upbeat music and SFX, no pressure (guests still leave politely with no penalty). The framework lists 7 future events as disabled designs. No second event was added; rush hour needs a Studio check first. |
| 5 World | ✅ 🧪 | 8 plots and every requested plaza element. Lighting and plants as before, plus new flower boxes and awnings. Mobile performance counted, not measured. |
| 6 Audio audit | ✅ 🧪 | Every listed moment mapped to an existing licensed ID (AUDIO_ASSETS.md). No new IDs; nothing listened to. |
| 7 Economy | ✅ | ECONOMY_VALIDATION.md: simulated against the hypotheses. Two changes made (journal thresholds, rush spacing). |
| 8 Architecture | ✅ | ARCHITECTURE.md "Ready for later versions"; nothing from 0.8+ implemented. |
| 9 QA | 🟡 | Automated suite after every change. Multiplayer, NPC navigation, saving and duplicate rewards are covered in the mock e2e; mobile layout is simulated. Real devices and Studio are not tested. |
| 10 Delivery | ✅ | rbxlx (Rojo build), source, commits, CHANGELOG, SPEC_STATUS, RELEASE_MANIFEST, automated results, performance counts, preview renders (approximate, not Roblox screenshots), known issues, rollback, friends checklist. **Studio results: none (blocked).** |

## v0.6.0 brief: phase by phase

| Phase | Status | Notes |
|---|---|---|
| 1 Baseline + Studio playtest | ❌ | **Not possible here:** no Roblox Studio, no Studio MCP server and no attached computer in this environment. The baseline suite was green before work started. The owner's Studio checklist is TESTING.md B35–B52. |
| 2 Drink-prep feel | ✅ 🧪 | See CHANGELOG 0.6.0. There's no blender or straw step by design (no lengthy animations); the shaker shell and seal press cover "shaker" and "sealing". |
| 3 Audio | ✅ 🧪 | All three groups and sliders, playlist with transitions, the listed SFX categories, ambience (birds, rain, café chatter, door chime). Equipment and "evening" ambience are covered by the night jazz/piano mood, not a separate bed. Every asset ID came from the licensed partner accounts and was measured; **none were listened to**. |
| 4 Environment | 🟡 | Day/night, gentle rain and a cozy night are done. **8 plots and the plaza buildings** (market, showroom, equipment store, library, specials board, leaderboard, festival space) move to 0.7: they need a town layout change, which is risky without a Studio check. Performance counted, not measured (PERFORMANCE.md). |
| 5 Customization | ✅ 🧪 | 34 items, all requested categories except cups (0.7) and wall-mounted signs (signs stand on the floor). Themes, filtered naming and persistence are done, and nothing can block stations, doors or customer paths. |
| 6 Recipe experimentation | ✅ 🧪 | Recipe Lab on the shaker bench, using the existing catalog. Server-validated, rewards paid once, hints, discovery celebration, Recipe Book integration (discovered secrets join the book and the menu). No monetized randomness. |
| 7 Customers | 🟡 | Sipping only. Personalities exist; journal, regulars and rush hour → 0.7. |
| 8 Employees + Tier 3 | ⏳ | → 0.7 (owner's fallback). |
| 9 Multiplayer | ⏳ | → 0.8 (owner's fallback). Visiting other cafés already works; stealing and PvP are impossible (stations are owner-only). |
| 10 Interface + Figma | ✅ | Figma BrownSugar/InkSoft variables updated. The decor bar and Decorate tabs keep chat and touch controls clear (layout test). |
| 11 Testing | 🟡 | Automated, simulated and real-Studio results are kept apart in TESTING.md. **The 30-minute fresh session was not run** (no Studio). |
| 12 Release | ✅ | Version 0.6.0 (dev) in Settings, `BobaBaristaSimulator_v0.6.0-dev.rbxlx` (Rojo build), RELEASE_MANIFEST.json, CHANGELOG, KNOWN_ISSUES, AUDIO_ASSETS, PERFORMANCE, ROLLBACK, PLAYTEST_GUIDE, preview renders (approximate, not Roblox screenshots). |
