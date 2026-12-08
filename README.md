# Boba Brew Simulator

*Brew happiness, one cup at a time.*

A cozy social Roblox simulator about **making** bubble tea: choose a cup, steep tea with a
hold-and-release minigame, add milk and fruit, scoop toppings, pick ice and sweetness, shake
to the rhythm, seal, and serve charming customers in your own pastel boba shop.

**Status: Phase 1 vertical slice — code complete, NOT yet playtested in Roblox Studio.**
See [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) and [docs/TEST_PLAN.md](docs/TEST_PLAN.md).


## Preview (approximate renders, not Roblox screenshots)
Rendered from the real world-building code with three.js — layout and colours are accurate,
Roblox lighting/materials/UI are not shown. See [tools/preview](tools/preview/README.md).

| | |
|---|---|
| ![Village](docs/preview/1_village_overview.jpg) | ![Upgraded shop](docs/preview/2_upgraded_shop.jpg) |
| ![Behind the counter](docs/preview/3_behind_the_counter.jpg) | ![Starter shop](docs/preview/5_starter_shop.jpg) |

## Open & run (on your computer)

**First time? Follow [docs/STUDIO_QUICKSTART.md](docs/STUDIO_QUICKSTART.md)** — setup, test shortcuts, what to check.

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then in this folder: `rokit install`.
2. Install the **Rojo** plugin in Roblox Studio (Plugins → Manage / Creator Store "Rojo").
3. Either:
   - **Live sync:** `rojo serve`, open a new Baseplate in Studio, click *Connect* in the Rojo plugin; or
   - **Build a place file:** `rojo build -o BobaBrew.rbxl`, then open `BobaBrew.rbxl` in Studio.
4. Press **Play**. You spawn behind the counter of your shop; a customer walks up within ~10 seconds.

The world (village, 6 shops, stations, lighting) is built by script at server start, so the
place file itself stays tiny and fully reviewable in Git.

**To test saving in Studio:** Game Settings → Security → *Enable Studio Access to API Services*.
Studio uses a separate DataStore (`BobaBrew_Studio_v1`) from live servers (`BobaBrew_Live_v1`).
Without API access the game runs in memory-only mode and says so in Settings.

**Multiplayer test:** Studio → Test → Clients and Servers → 2–6 players → Start.

## Checks you can run without Studio

```bash
./scripts/test.sh   # syntax, 48 unit tests, 14 UI smoke tests, 14 server e2e tests, HUD layout (9 devices), economy sim
```
Needs Rust/cargo once to build the tiny Luau runner in `tools/luau-runner` (uses the official Luau VM via `mlua`).

## How to…
| Task | Where |
|---|---|
| Add a recipe | Append to `src/shared/Config/Recipes.luau` (tests verify ingredients/unlocks) |
| Add an ingredient | `src/shared/Config/Ingredients.luau` |
| Tune the economy | `src/shared/Config/Economy.luau`, then run the sim — see [docs/ECONOMY_BALANCE.md](docs/ECONOMY_BALANCE.md) |
| Add a customer personality | `src/shared/Config/Customers.luau` |
| Add a shop theme | `src/shared/Config/Themes.luau` (tests check every colour) |
| Add a shop upgrade / cosmetic | `Economy.Upgrades` + a prebuilt model in `WorldService.buildShop` cosmetics |
| Change a sound / music track | Edit `src/shared/Config/Audio.luau` — see [docs/ASSET_REGISTRY.md](docs/ASSET_REGISTRY.md) |
| Monetization | Off by flag; see [docs/MONETIZATION.md](docs/MONETIZATION.md) |
| Publish safely | [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) |

## Design
UI is designed in Figma first: [Boba Brew — First Minute UI](https://www.figma.com/design/0sindhJyxZGN6L9DJGLYhp)
(row ① = old HUD, row ② = current first-minute flow; colours are bound to the palette in `src/shared/Config/Palette.luau`).

## Docs
[Game design](docs/GAME_DESIGN.md) · [Architecture](docs/ARCHITECTURE.md) · [Roadmap](docs/DEVELOPMENT_ROADMAP.md) ·
[Economy](docs/ECONOMY_BALANCE.md) · [Test plan & results](docs/TEST_PLAN.md) · [Playtest guide](docs/PLAYTEST_GUIDE.md) ·
[Known issues](docs/KNOWN_ISSUES.md) · [Assets](docs/ASSET_REGISTRY.md) · [Changelog](CHANGELOG.md)
