# Test Plan & Results

Legend — **Automated** (runs code), **Static** (compile/syntax only), **Simulated** (mocked Roblox APIs),
**Studio** (real Roblox playtest). Never mark Studio items passed without actually running them.

## A. Automated / static / simulated — run `./scripts/test.sh`
| Check | Type | Result (2026-12-03) |
|---|---|---|
| All 42 .luau files compile (Luau VM via mlua) | Static | ✅ 0 errors |
| Unit tests: drink rules, scoring, recipe match, orders, serve, duplicate-serve prevention, remakes, discovery, purchases, levels, rewards, data migration/sanitize/locks/receipts, rate limiter, config integrity, guide | Automated | ✅ 43/43 |
| Mutation check: removing the "consume drink before evaluate" line makes 2 tests fail | Automated | ✅ caught |
| Smoke: CupBuilder for all recipes; world build (6 shops, all stations/prompts); plot claim/release + distance ownership; all 9 NPCs; HUD/panel/menus init; every station × 7 drink states; all menus | Simulated | ✅ 11/11 |
| Mutation check: invalid palette color in Menus is caught by smoke test | Simulated | ✅ caught |
| Economy simulation | Simulated | Ran — see ECONOMY_BALANCE.md (targets partly missed, documented) |
| Type checking (luau-analyze strict) | Static | ❌ Not run — tool unavailable in this environment |

The mock does **not** validate Roblox property names, rendering, physics, replication, DataStores or input.

## B. Studio playtests — NOT YET RUN (owner to run; record results here)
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
