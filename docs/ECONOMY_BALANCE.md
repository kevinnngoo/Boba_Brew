# Economy Balance

All numbers: `src/shared/Config/Economy.luau` (+ `unlockCost`/`baseReward` in Recipes).
Simulation: `tools/economy_sim.luau` drives the **real** `ShopSession` rules with simulated players
(200 seeded runs × 120 min per profile). Latest output: [economy_sim_output.txt](economy_sim_output.txt).

**The profiles are assumptions, not measurements** (drink time, mistake rate, minigame quality).
Replace them with analytics/playtest data once available.

## Reward formula
`coins = round(baseReward × starMult[stars] × (1.25 if large cup)) + tip + firstDrinkBonus`
starMult = 0.7 / 1.0 / 1.3 · XP = 10 + 5×(stars−1) · rejected drinks pay 0 and cost 0.

## Results — first pass (superseded, kept for the log)
| Milestone (target) | Casual 70s/drink | Average 50s | Skilled 34s |
|---|---|---|---|
| First drink (1–2 min) | 1.6 min ✅ | 1.2 ✅ | 0.9 ✅ |
| First purchase (5–10 min) | 6.8 ✅ | 4.4 (slightly early) | 2.8 (early) |
| First new recipe (10–15 min) | 15.8 (slightly late) | 9.9 ✅ | 5.9 (early) |
| First 350+ coin purchase (20–40 min) | never in 2h ❌ | 106 min ❌ | 62 min ❌ |
| Unspent coins @ 120 min | 158 | 219 | 472 |

## Results — after Tier 2 + themes (2026-12-03, "goal" policy: saves for Tier 2 once Lv 3)
| Milestone (target) | Casual 70s/drink | Average 50s | Skilled 34s |
|---|---|---|---|
| First drink (1–2 min) | ✅ | 1.2 ✅ | 0.9 ✅ |
| First recipe (10–15 min) | 16.7 (slightly late) | 10.8 ✅ | 6.5 (early) |
| Tier 2 expansion / first 350+ purchase (20–40 min) | 65.5 ❌ late | 41.5 ≈ ✅ | 24.9 ✅ |
| Level @ 120 min (max 15) | 6 | 8 | 10 |
| Unspent coins @ 120 min | 102 | 153 | 207 |

With the "cheapest" policy nobody expands within 2 h, so the Upgrades screen pins Expand as a goal.
Full output: [economy_sim_output.txt](economy_sim_output.txt). Profiles remain assumptions.

## Findings (first pass)
- ✅ **No runaway coin hoarding** (the Brainrot Elf Factory issue): unspent coins stay < 500 after 2 h
  because there is always something meaningful to buy.
- ✅ First drink / first purchase / first recipe land close to targets for casual–average players.
- ❌ "Significant upgrade in 20–40 min" is missed. Cause: the sim buys the *cheapest* item first, and
  there are many cheap items, so big items get postponed. Real players may save for a goal instead.
  Not fixed by tuning yet on purpose — the real fix is a Phase 2 **Tier 2 shop expansion** as a
  visible savings goal, then re-run the sim with a "save for goal" policy.
- ⚠ Casual players reach only Lv 6 in 2 h; skilled players hit max level (10) by ~113 min →
  Phase 2 needs more levels/content or a cosmetic prestige track before launch.

## Tuning pass log
1. Initial: recipe costs 120–720, Pro Kettle 420 → average first 400+ purchase rarely within 2 h.
2. Lowered recipe costs (100–600) and Pro Kettle (350); sim policy changed to cheapest-first across all items.
3. Added Tier 2 (tried 800 → 650 → 550 coins, Lv 3) and themes (250–550); added "goal" policy and a
   queue-throughput model; extended levels to 15. Casual is still late — deliberately not over-tuned
   until real drink times are measured.
