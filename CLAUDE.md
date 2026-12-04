# Boba Brew — notes for AI assistants

- Rojo project. `src/shared` → ReplicatedStorage.Shared, `src/server` → ServerScriptService.BobaServer,
  `src/client` → StarterPlayerScripts.BobaClient. Requires use `require(script.Parent.X)` style.
- **Server is authoritative.** Game rules live in pure modules under `src/shared/Logic`
  (DrinkLogic, ShopSession, EconomyLogic, DataSchema, Guide, RateLimiter) with NO Roblox APIs.
  Roblox services (`src/server/Services`) are thin wrappers that add remotes, ownership,
  distance and rate-limit checks. Keep it that way so rules stay unit-testable.
- Content is data-driven: `src/shared/Config/*`. Never hard-code recipe/economy numbers in services.
- Run `./scripts/test.sh` after every change. Add unit tests for any rule change and keep the
  smoke test (`tests/smoke`) building every UI state.
- Be honest about verification: the smoke mock does not prove anything renders in Roblox.
  Record real Studio playtest results in `docs/TEST_PLAN.md`; never mark untested items as passing.
- Monetization stays behind `FeatureFlags.Monetization = false` with no product IDs until the owner approves.
- Audio comes only from Roblox's official licensed partner accounts (ProSoundEffects, APMOfficial);
  never random user uploads. See docs/ASSET_REGISTRY.md for how each was checked.
- Do not publish, touch production experiences, or push without the owner's approval.
