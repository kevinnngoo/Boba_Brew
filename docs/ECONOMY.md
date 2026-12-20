# Economy Balance

All numbers: `src/shared/Config/Economy.luau` (+ `unlockCost`/`baseReward` in Recipes).
Simulation: `tools/economy_sim.luau` drives the **real** `ShopSession` rules with simulated players
(200 seeded runs × 120 min per profile). Latest output: [economy_sim_output.txt](economy_sim_output.txt).

**The profiles are assumptions, not measurements** (drink time, mistake rate, minigame quality).
Replace them with analytics/playtest data once available.

## Reward formula (0.5.0)
```
base   = baseReward × starMult[stars] × (1.25 if a large cup was ordered and used)
coins  = round(base) + tip + firstDrinkBonus
       + round(base × masteryBonus[tier before this serve])   -- 0 / 5 / 10 / 15 %
       + round(base × streakBonus(streak))                    -- 0 below 3 in a row, then +10 % per perfect cup, max +50 %
       + round(base × 0.5 if today's special)                 -- never on the very first drink
xp     = 10 + 5×(stars−1), × 1.5 if today's special
```
starMult = 0.7 / 1.0 / 1.3. Rejected drinks pay 0, cost 0 and reset the streak.
One-time coins: mastery tiers 20 / 50 / 120 (at 5 / 15 / 40 accepted serves of that recipe), and book-section
collections 60 / 200 / 500 / 800 (serve every recipe in the section once). All of these are in `Config/Economy.luau`.

**Why these bonuses are small:** they reward active, accurate play (spec §12, §16) without making
early coins snowball. The largest stack (Gold mastery + max streak + special) is +115 % of base on one drink,
reachable only by a skilled player many hours in.

## Results — 0.5.0 (2026-12-20, 28 recipes, mastery/streak/special on)
Daily special is simulated as in the live game. Profiles are still assumptions.
| Milestone (spec target) | Casual 70s/drink | Average 50s | Skilled 34s |
|---|---|---|---|
| First drink (≤ 2 min) | 1.6 ✅ | 1.2 ✅ | 0.9 ✅ |
| First upgrade (5–8 min) | 6.3 ✅ | 4.2 (slightly early) | 2.7 (early) |
| First new recipe (≤ 5 min) | 7.1 (late) | 4.6 ✅ | 2.8 ✅ |
| Shop expansion (30–60 min, "goal" policy) | 46.0 ✅ | 29.8 ✅ | 17.2 (early) |
| First employee (20–35 min, 0.7.0 "goal" policy) | 58 (late) | 35.3 ✅ (edge) | 20.5 ✅ |
| Tier 3 café (0.7.0, no spec target) | never in 120 min | 92.7 | 52.1 |

**0.7.0 staff:** one-time hires, no wages (nothing drains). The goal policy now saves for the cheapest available
staff member before the next tier. The Cashier went from 250 to 180 🪙 so an average player hires in the 20–35 min
window. Junior Barista: starter drinks only, 2-star coins × 45 % (6–7 🪙 per drink, about one per 40 s while the
owner is active), no XP. The simulator assumes it never runs out of second guests, so that's an upper bound.

Change that moved first-recipe from 9.3 → 4.6 min (average): new starter **Jasmine Milk Tea** at Lv 2 for 45 coins.
Full output: [economy_sim_output.txt](economy_sim_output.txt).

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
