# Security

The server is authoritative over all gameplay state. Clients send **intents** ("add milk", "serve");
the server decides what happens and how much it pays. Rules live in pure modules (`src/shared/Logic`)
and are unit-tested. The services in `src/server/Services` add the Roblox-specific checks below.

## Remotes (`src/shared/Net.luau`)

| Remote | Direction | Server checks |
|---|---|---|
| `Act` (RemoteFunction) | client → server | Rate limit (14 burst, 7/s). Action must be a known string. Argument shape checked per action (string id or 0–1 number). Player must own a plot and stand within 13 studs of **their own** station for that action. Then `DrinkLogic.apply` runs the state machine: needs a cup, not already sealed, ingredient exists, is unlocked at the player's level, is not a duplicate, and the cup isn't full. Minigames have server-enforced minimum durations (brew 1.0 s, shake 1.2 s), and client-reported quality is clamped to 0–1. |
| `Act("serve")` | client → server | A customer must be waiting at **this player's** counter. The drink must be sealed. The drink is consumed **before** grading, so a double-submit can never pay twice. Rewards come from `EconomyLogic` only. |
| `Shop` (RemoteFunction) | client → server | Rate limit (5 burst, 1.5/s). Kind must be in the whitelist. The server re-checks level, coins and ownership (`EconomyLogic.canBuy`). Secret recipes can't be bought. |
| `Settings` (RemoteEvent) | client → server | Rate limit. Must be a table. Volumes must be real numbers and are clamped to 0–1. `reducedMotion` is accepted only as a boolean. Other keys are ignored. |
| `Tutorial` (RemoteEvent) | client → server | Rate limit. Only `"skip"` or `"finish"`, and `"finish"` only after the first serve (step ≥ 2). Anything else is ignored. |
| `Dev` (RemoteFunction) | client → server | **Created only when `RunService:IsStudio()`**, and the handler re-checks it. It doesn't exist on live servers. Studio uses a separate DataStore (`BobaBrew_Studio_v1`). |
| `State`, `Fx` | server → client | Display only. Nothing the client sends back is trusted. |

## Never trusted from the client
Cash, prices, rewards, tips, XP, ingredient ownership or unlocks, recipe unlocks, upgrade ownership,
purchase entitlements, tutorial completion, customer satisfaction, drink accuracy. Minigame "quality" is
the only client-reported number: it is clamped, needs a minimum real duration, and can only move a drink
from 2 to 3 stars (it can never create coins for a wrong drink).

## Data and purchases
- Session lock with a stale-lock steal. A failed load **never** saves over existing data (memory-only mode,
  with a warning shown in Settings). Data from a newer schema version is never downgraded.
- Numbers are sanitized on load (no negatives, no NaN or infinity).
- `ProcessReceipt` is idempotent: receipts are stored per purchase id, grants are skipped if already seen,
  and the receipt list is trimmed to the newest 100. Monetization is **off** (`FeatureFlags.Monetization = false`)
  and no product IDs exist.

## Planned features: rules to keep
- **Player orders between cafés (§17):** pay no coins between accounts (only XP or cosmetic stamps, daily
  capped), so alts can't farm.
- **Furniture placement (§13):** validate on the server (grid bounds, owned item, no overlap with
  station or path keep-out boxes).
- **Café names:** `TextService:FilterStringAsync` for broadcast, with fixed length limits. No unrestricted
  free text anywhere else.

## Tests that cover this
`tests/ShopSession.spec.luau` (double serve, locked items, minimum durations), `tests/Misc.spec.luau`
(rate limiter, schema sanitize, locks, receipts), `tests/smoke/run_server_e2e.luau` (real services: distance,
ownership, malformed arguments, serve spam, rate-limit bursts, Dev remote absent outside Studio).
