# Economy validation (0.7.0-rc1)

**These are simulated numbers, not playtest results.** `tools/economy_sim.luau` runs the real game rules
(`ShopSession`, `EconomyLogic`, `Journal`, `EventLogic`) with simulated players: 200 seeded runs × 120 minutes
for each profile. The drink times, accuracy and quality per profile are guesses and should be replaced with
real playtest data. The full output is in [economy_sim_output.txt](economy_sim_output.txt) and is regenerated
by `./scripts/test.sh`.

New in rc1:
- Guests come from the real 12-customer catalog, weighted by rarity, with the VIP from Lv 4.
- The journal grants its real rewards, and Bao's guests count too.
- Rush hour runs through the real EventLogic. The simulated player never goes AFK, so rushes happen at the
  maximum rate.

## Against the hypotheses (policy "goal": save for the next hire, then the expansion)
| Milestone | Hypothesis | 0.7.0-dev sim | **rc1 sim** | Verdict |
|---|---|---|---|---|
| First recipe (average) | ~4.6 min | 4.6 | **4.7** | ✅ on target |
| First purchase (average) | ~4.2 min | 4.2 | **4.1** | ✅ |
| First hire (average) | ~35 min | 35.3 | **29.8** | ✅ inside the spec's 20–35 min window. VIP and rush coins pull it ~5 min earlier. |
| Tier 3 (average) | ~93 min | 92.7 | **84.8** | ✅ reachable in one 2 h session; still the session's big goal |
| Tier 3 (skilled) | ~52 min | 52.1 | **47.6** | ✅ |
| Tier 3 (casual, age ~9) | none set | never | **never in 2 h** (Tier 2 at 40 min, first hire at 47 min) | 🟡 accepted: Tier 3 is a second-session goal for young players |

## Is Tier 3 too slow?
No. For an average player it now lands at about 85 min, with steady goals before it (below). Lowering its cost
would leave the second hour emptier. The casual profile reaches Tier 2 and a hire in its first session, and
Tier 3 in its second.

## Goals across a 2-hour session (average player)
| Minute | Goal reached |
|---|---|
| 1 | first drink |
| 4 | first purchase / first recipe learned |
| 8 | first rush hour |
| 11 | first journal friend (+25 🪙) |
| 21 / 33 / 47 / 67 / 92 | levels 4 / 5 / 6 / 7 / 8, each unlocking ingredients or recipes |
| 25 | Tier 2 shop |
| 30 | first hire (Mika) |
| 45 | first Regular (their personal gift: furniture or a secret-recipe tip) |
| 85 | Tier 3 café + Bao |
| 114 | first Best Friend, in about 1 of 4 runs (title + photo) |

Additional goals the sim doesn't model: secret recipes, mastery tiers, collections, decorating, and the second
and third hires.
- The longest gap between listed goals is 45 → 85 min. Levels 6 and 7, the Server hire at Lv 4 and recipe
  learning fall inside it.
- Average rewards per 2 h session: about 6 rush hours (+77 🪙), journal rewards +338 🪙 and about 3.6 VIP visits.

## Changes made because of the sim
1. **Journal thresholds raised** from 2 / 5 / 10 serves to **3 / 8 / 20**. Coins changed from 30 / 100 to
   **25 / 80**.
   - With the first thresholds, the ~130 serves of an average session spread over 12 guests made almost every
     guest a Best Friend in one sitting.
   - That paid about 1,400 🪙 and left no long-term journal goal.
   - Now: the first friend comes at ~11 min, the first Regular at ~45 min, and Best Friends become a
     multi-session goal.
2. **Rush hour spacing** widened from 10–14 to **14–19 min of active play**. The first version produced 8 rushes
   per 2 h, too many to feel special. It's now about 6.
3. No price changes. Staff and tier prices are unchanged from 0.7.0-dev.
