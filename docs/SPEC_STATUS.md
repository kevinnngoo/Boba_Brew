# Spec status: Boba Barista Simulator

Status of every section of the "Boba Barista Simulator: Complete Roblox Game Development Specification"
(received 2026-12-20) against this repository. It is updated with each milestone.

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
Everything since is verified only by the headless suite (`./scripts/test.sh`).

| § | Area | Status | Notes / what's missing |
|---|---|---|---|
| 1–3 | Role, vision, pillars | ✅ | Pillar A (drink making) is the focus so far; B–E are partial (see below). |
| 4 | Core loop | ✅ 🧪 | Cup → tea (steep minigame) → milk/flavor → toppings → ice/sweet → shake minigame → seal → serve. The server grades the drink and pays coins + XP. |
| 5 | World: Boba Bay | 🟡 | Plaza, fountain, benches, lanterns, cherry trees, stream and bridge are built. **6 plots, the spec asks for 8.** The "Ingredient Market" and "Decor & Furniture" storefronts are decorative (labelled "soon"). The equipment store, recipe library, leaderboard, plaza specials board and festival area are not built (the daily special shows on each café's chalkboard). No day/night, rain or weather (fixed ClockTime 15.2). |
| 6 | Drink stations | ✅ 🧪 | Brewer, Mix-ins, Toppings, Ice & Sugar, Shake & Seal, Counter. Milk and flavor share the Mix-ins station, and the cup is picked at the Brewer. **No blender**, no straw step. The visible cup has liquid layers, a swirl when shaken, pearls, jelly, foam, a sealed lid and a straw. |
| 6 | Order accuracy | ✅ | Recipe, toppings, cup, ice, sweetness and quality. A minor miss lowers stars; it never fails the order. A "remake" costs nothing and lists what was missing or extra. Service time feeds personal bests but doesn't lower rewards yet (deliberately kind to beginners). |
| 7 | Recipes | ✅ | **22 regular recipes (6 starter / 8 intermediate / 8 advanced), matching the spec's names, plus 6 signature secrets** (Strawberry Dream, Golden Mango, Midnight Taro, Moonlight Matcha, Sunset Pearl, Cloud Nine). See [RECIPE_CATALOG.md](RECIPE_CATALOG.md). |
| 7 | Recipe book | ✅ 🧪 | Sections by tier, portraits, ingredients, unlock requirements, silhouettes and hints for secrets, stars, times served, perfect count, **mastery progress, personal-best time, daily special**, and collection rewards with titles. |
| 8 | Ingredients | 🟡 | All 6 teas, 12 milks/flavors and 11 toppings from the spec, plus honey, caramel, sakura, cloud foam and rainbow jelly. They unlock by level. **No inventory or market yet**: ingredients are unlimited once unlocked (see the ECONOMY decision below). |
| 9 | Customers | 🟡 | 9 original personalities with favorites and lines. Arrival, queue (tier 2), order bubble, patience, reactions, hearts, leaving. **Not yet:** seating and drinking, a customer journal, returning regulars, VIP/influencer types. |
| 10 | Café tiers | 🟡 | Tier 1 Stand and Tier 2 Neighborhood Shop (second queue slot, patio and seats). **Tiers 3–5 not built.** |
| 11 | Equipment | 🟡 | 6 upgrades (tip jar, kettle, shaker, stools, lights, flower boxes). Kettle and shaker widen the minigame zones. No visual equipment transformations, ice machine, refrigerator or terminal. |
| 12 | Employees | ⏳ | Not started. Planned for milestone 0.7 (see the plan below). |
| 13 | Customization | 🟡 | 8 coordinated themes; the spec's 6 are covered. **No grid furniture placement, café naming, uniforms or cup designs.** |
| 14 | Reputation | 🟡 | Reputation goes up on perfect drinks and is shown on the HUD, but it unlocks nothing yet and gives no improvement suggestions. |
| 15 | Mastery and progression | 🟡 | Barista level (15 levels). **Per-recipe mastery** (Bronze 5 / Silver 15 / Gold 40 serves: one-time coins plus a +5/10/15% bonus on that drink) and **collections** (one title per book section) are new in 0.5.0. No café level separate from tiers, and no prestige (by design until the core loop is proven). |
| 16 | Active play | 🟡 | **Daily special** (+50% coins and XP, ordered more often, starred on the chalkboard) and **perfect streak** (3+ perfect cups in a row: +10% per cup, up to +50%) are new in 0.5.0. Rush hour, signature orders, catering, deliveries and the barista challenge are not built. |
| 17 | Multiplayer and social | 🟡 | Visitors can walk into any café; only the owner can use its stations. No player orders, co-op, showcase, leaderboards, emotes or photo spots. |
| 18 | Seasonal | ⏳ | Content is data-driven, so seasons can be config, but there is no season scheduler yet. |
| 19 | Audio | ✅ 🧪 | 24 licensed sounds (ProSoundEffects / APMOfficial) in SoundService groups, with music and SFX sliders that persist. **No separate ambience slider yet.** The owner hasn't confirmed every sound by ear. See [AUDIO_ASSETS.md](AUDIO_ASSETS.md). |
| 20 | Animation and feel | 🟡 🧪 | Tweened cup building, a shake swirl, flying coins, confetti, hearts, pops. Reduced motion is respected. No employee animations (no employees yet). |
| 21 | UI and art | ✅ 🧪 | Figma design system and first-minute flow, pastel tokens and progressive disclosure. Layout is tested on 9 phone and tablet sizes, avoiding chat, the thumbstick and the jump button. See [ART_DIRECTION.md](ART_DIRECTION.md). |
| 22 | Onboarding | ✅ 🧪 | Welcome banner, coach chip, floor trail and ring, scripted first order, first-serve celebration, then the upgrade goal bar and a NEW badge. Skip is in Settings. The spec's step 7 (first purchase) lands at about 4 min and step 8 (second recipe) at about 4.6 min in the average sim. |
| 23 | Economy | ✅ | Formulas and simulation results are in [ECONOMY.md](ECONOMY.md). One currency (coins) plus XP. Targets are compared there; profiles are assumptions until real analytics exist. |
| 24 | Monetization | 🟡 | Server receipt processing is idempotent. **`FeatureFlags.Monetization = false`, with no product IDs**, until the owner approves. No passes are created. See [MONETIZATION.md](MONETIZATION.md). |
| 25 | Data | ✅ | Versioned schema with migrations and sanitizing, a session lock with stale-lock steal, retries, and a refusal to overwrite after a failed load or with data from a newer version. Studio and live stores are separate. Furniture and employee persistence: n/a yet. |
| 26 | Architecture | ✅ | Pure rules in `src/shared/Logic`, thin services, data-driven config, feature flags, Rojo and Git. |
| 27 | Security | ✅ | See [SECURITY.md](SECURITY.md). |
| 28 | Performance | 🟡 🧪 | Parts counted by the smoke test (about 4k parts for 6 shops). Client FPS, memory and server heartbeat need a Studio or device measurement. |
| 29 | Analytics | 🟡 | Funnel steps 1–7, served, remake, level, discovery, mastery, collection, purchase. No session-length or returning-player events yet. |
| 30 | Dev tools | 🟡 | Studio-only panel (coins, XP, level, unlock all, finish tutorial, wipe save). The remote doesn't exist outside Studio. No customer spawn, event trigger or simulated purchase yet. |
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
| **0.5.0** (this) | Spec catalog (22 + 6 recipes, spec ingredients), recipe mastery, collections, daily special, perfect streak, personal bests, version in Settings, manifest, spec docs | Pillars A/D. Gives players goals at 5 / 15 / 30 min without new systems. |
| 0.6.0 | 8 plots and plaza buildings (market, recipe library, leaderboard, specials board); day/night and rain; ambience slider | §5, the spec's "8 players". Fixes the visible gap first. |
| 0.7.0 | Employees (Junior Barista, Cashier) with limited, transparent automation; Tier 3 | §12. Manual play stays more rewarding (employees only make starter drinks at 1 star). |
| 0.8.0 | Grid furniture placement (server-validated, keeps station paths clear); café naming via TextService | §13, pillar C. |
| 0.9.0 | Customer journal and regulars; rush hour; signature orders | §9, §16. |
| 0.10.0 | Visiting perks, player orders (anti-farm: no coins between accounts), leaderboards | §17, pillar E. |
| Later | Seasons, prestige, Tiers 4–5, monetization (only with owner approval) | Only after real playtests show the loop is fun. |
