# Architecture

```
src/shared/            (ReplicatedStorage.Shared)
  Config/              data: Ingredients, Recipes (tiers), Economy (mastery, streak, daily special, collections), Customers, Audio, Palette, FeatureFlags, Themes, Version
  Logic/               PURE rules, no Roblox APIs (unit-tested):
    DrinkLogic         drink state machine, scoring, recipe matching, order generation
    ShopSession        per-player authoritative state: order, drink, serve, rewards, streak, mastery, collections, best times, discovery, purchases
    EconomyLogic       levels, rewards (+ mastery/streak/special bonuses), daily-special pick, purchase checks
    DataSchema         save defaults, migrations, sanitizing, session-lock decision
    Guide              next station + order checklist (drives marker, checklist, tutorial)
    RateLimiter        token bucket
  CupBuilder           drink snapshot -> 3D cup Model (used by client preview and server held cup)
  Net, Util
src/server/            (ServerScriptService.BobaServer)
  init.server          create remotes; Init() then Start() each service
  Services/PlayerDataService   DataStore load/save, session lock, autosave, BindToClose
  Services/WorldService        builds village + 8 shops + plaza buildings; plot ownership; station distance checks
  Services/CustomerService     part-built NPCs (no Humanoid), per-shop line (capacity from shop tier), tween movement, bubbles, reactions
  Services/OrderService        remotes -> ShopSession, validation, held cup, state sync, analytics
  Services/BobaAnalytics       AnalyticsService funnel + custom events (pcall-wrapped)
  Services/PurchaseService     idempotent ProcessReceipt, disabled by flag
src/client/            (StarterPlayerScripts.BobaClient)
  Controllers/Store            mirror of server state; Act/Shop invocations
  Controllers/HUD              responsive root, stats, order checklist, toasts, result card, tutorial coach
  Controllers/StationPanel     station UIs + minigames (steep, shake), cup preview
  Controllers/CupPreview       animated ViewportFrame cup
  Controllers/Menus            recipe book, upgrades, settings
  Controllers/WorldInteraction prompts (owner-only), serve, ▼ Next marker
  Controllers/AudioController  sound registry playback, volume groups
```

The spec's suggested tree maps onto these modules: RecipeCatalog → Config/Recipes, IngredientCatalog → Config/Ingredients,
Economy → Config/Economy + Logic/EconomyLogic, DrinkService/OrderService → OrderService + Logic/ShopSession,
UIController → HUD/Menus/StationPanel, DrinkController → StationPanel + CupPreview, TutorialController → Logic/Guide + HUD coach,
EffectsController → HUD (flyCoins/confetti) + CustomerService (hearts). FurnitureService (0.6.0) and EmployeeService (0.7.0:
staff NPCs; rules in Logic/EmployeeLogic + ShopSession, tuning in Config/Employees) are built. Services not built yet
(QuestService, …) are listed in [SPEC_STATUS.md](SPEC_STATUS.md).

## 0.7.0-rc1 modules
- **Config/Journal + Logic/Journal:** familiarity levels and one-time rewards, Regular/VIP modifiers, guest
  picking by rarity and level. OrderService calls it on arrive and serve; Bao's serves go through
  `OrderService.guestHooks`.
- **Config/Events + Logic/EventLogic + Services/EventService:** an active-play event clock, tier-scaled mods,
  start/end. EventService plugs into `OrderService.modsFor`, `eventView`, `serveHooks` and
  `CustomerService.setRush`.
- **Logic/StaffRoute:** furniture-proof staff lanes on `CafeLayout.Paths`.
- **Services/PlazaService:** the server-local leaderboard. The plaza prompts (tag `BobaPlaza`, attribute
  `Menu`) are handled in WorldInteraction.

**Server hooks** (any future service can subscribe without touching OrderService's rules):

| Hook | Fires when |
|---|---|
| `joinHooks` | player loaded + shop claimed |
| `shopHooks` | purchase |
| `serveHooks` | accepted serve |
| `guestHooks` | a guest got a drink (player or staff) |
| `CustomerService.listeners.ordered` / `.sipDone` | a guest ordered / finished their drink |

## Ready for later versions (not implemented)
| Future feature | Where it plugs in |
|---|---|
| More shop tiers | Append to `Economy.ShopTiers`; add a model branch in `WorldService.applyCosmetics(tier)`. Events and staff already read the tier. |
| Staff mastery | `data.staffWork` is already counted and saved. Levels in `Employees.MasteryPlan`. Perks would go through `ShopSession:staffPerk`. |
| More customers / seasons | Add entries to `Config/Customers` (archetype, rarity, minLevel, gift). The journal and picker pick them up. A season could filter by a `season` field in `Journal.pick`. |
| New events (matcha hour, student rush, VIP visit, rain, mystery order, festival) | Listed with `enabled = false` in `Config/Events`. New mod keys need a consumer: favourites override in `Journal.favorites`, archetype weight in `Journal.pick`, and so on. |
| Co-op catering / player orders | A server-wide event (`EventLogic` per server instead of per player) plus a shared reward hook in `serveHooks`. |
| Showcases / visiting | Plots and furniture are already replicated. Would add a "like" remote and a plaza board like PlazaService. |
| Global leaderboards | Swap PlazaService's source for an OrderedDataStore read every few minutes (the board UI stays the same). |
| Bakery / new stations | A station = a part tagged `BobaStation` + a `STATION_FOR` action + DrinkLogic steps. |
| Pets, prestige / franchise | New save fields via `DataSchema.defaults` + sanitize. Prestige would reset `coins/shopTier/employees` and keep `journal`, `titles` and `recipes`. |

## Key decisions
- **Server-authoritative pure core.** The client sends intents (`Act(action, arg)`), the server applies
  them with `ShopSession`; rewards are computed only on the server. The client re-renders from pushed state.
- **Duplicate-reward prevention:** `ShopSession.serve` consumes the drink *before* evaluating; the order
  is consumed on acceptance. A second serve finds no sealed drink/no order. Unit-tested + mutation-tested.
- **Minigame trust:** quality values come from the client (unavoidable for input-timing games) but are
  clamped to [0,1], NaN-safe, require a minimum real duration (server clock), and only affect the 3rd star
  (~30% bonus). Worst-case exploit gain is bounded and documented.
- **Ownership:** stations validate `nearStation(player, station)` against *the player's own plot* only.
  Other shops' prompts are disabled client-side; even if forced, the server rejects them.
- **Rate limits:** Act 14 burst / 7 per sec; Shop 5 / 1.5 per sec; settings/tutorial 5 / 1 per sec.
- **Procedural world** (no free models, no unknown scripts). ~1.3k parts total, StreamingEnabled off for the slice.
- **NPCs without Humanoids:** an anchored invisible root tweened between waypoints with welded body parts.
  Cheap, deterministic, no pathfinding failures; straight-line paths are designed into the shop layout.
- **Data:** one key per player, session lock `{jobId,time}` inside the record via `UpdateAsync`,
  5-min stale timeout, schema `version` + migrations, data from a newer version is never overwritten,
  failed loads kick without saving, separate Studio/live stores.

## Shop layout (plot-local studs, +Z faces the plaza)
Floor 32×24 centered z=-2 · Brewer (-10.5,-10) · Fridge (-3.5,-11.5) · Toppings (3.5,-10) · Ice&Sugar (10.5,-10)
· Shake&Seal (13,-1.5) · Counter (0,7) · customer queue (0,11.5) · tables (±12,17) · garden patch (-24,-2).
Plots: north row z=-74 at x=-64/0/64 facing +Z, south row z=+74 facing -Z.

## Client layout (HUD.layout)
Runs on viewport/safe-area change and when a station panel opens/closes. Works in "design px"
(screen px ÷ UIScale, scale 0.8–1.25). Reserved zones (`HUD.zones`): chat (desktop, top-left),
thumbstick and jump (touch). Placement: stats top-right · coach top-left when it fits beside the
stats, else under them · order card right with a line budget ending above the jump/menu · menu row
centred between thumbstick and jump (own UIScale) · station panel bottom-centre, shrunk below/beside
chat on small desktop windows. `tests/smoke/run_layout.luau` checks this geometry on 9 device sizes.

## Studio test tools
`Logic/DevCommands` (pure) + `Services/DevService`, which creates `BobaRemotes.Dev` only when
`RunService:IsStudio()`. The Settings menu shows the tools only if that remote exists.

## Tests
`./scripts/test.sh`: syntax → unit (`tests/*.spec.luau`) → smoke (client UI + world on the API-validated
mock) → server end-to-end (real services and remotes, virtual time) → layout → economy sim.
`tests/smoke/RobloxApi.luau` is generated by `tools/gen_api.py` from Roblox's API-Dump.json.
