# Game Design: Boba Barista Simulator

> Full spec coverage and the milestone plan: [SPEC_STATUS.md](SPEC_STATUS.md). Recipes: [RECIPE_CATALOG.md](RECIPE_CATALOG.md).


**Pillars:** Brew · Discover · Decorate · Grow · Connect. Phase 1 proves **Brew**.
**Guiding principle:** make the first cup fun before building an empire around it.

## Core loop (implemented)
Customer arrives → order bubble (recipe, ingredients with icons, cup size, ice, sweetness) →
**Tea Brewer**: pick cup, pick tea, *hold to steep, release in the green zone* →
**Mix-in Fridge**: tap milk/fruit/syrups (tap again to remove) →
**Topping Bar**: scoop toppings →
**Ice & Sugar**: two 4-step selectors →
**Shaker & Sealer**: tap *SHAKE* 3× when the heart is in the pink zone, then *Seal it!* →
**Counter**: serve → stars, coins, XP, customer reaction → customer sits, sips, leaves → next customer.

Design choices:
- **Stations are physical** (walk between them, Overcooked-lite) but compact, with a bouncing ▼ *Next* marker
  and a live ✓/○ order checklist so younger players never get lost.
- **Mistakes are cheap.** Remove a wrong ingredient with one tap; "Start over" needs a confirm tap;
  a wrong served drink → "could you remake it?" with what was missing/extra. No coins are ever lost.
- **Skill matters but is forgiving.** Accuracy (≥70% accepted) decides acceptance and the 2nd star;
  steep + shake quality (≥0.8) gives the 3rd star and sparkles. Ice/sweet off by one step = half credit.
- **Patience is generous** (4 min, +1 min with Comfy Stools, infinite in the tutorial). Leaving is polite and penalty-free.
- **No tea needed** for some drinks (Brown Sugar Boba) — the order bubble and panel say so explicitly.
- **Discovery:** with no order (or any time) you can experiment; sealing a secret combo discovers it
  (+coins, now orderable). Hints in the recipe book. No paid or random unlocks.
- **Accessibility:** every color cue has a text/icon twin (✓/○, "Order" badges, 🔒 Lv N), 44px+ touch targets,
  reduced-motion setting, separate music/SFX volume.

## Progression (implemented)
Level from XP (15 levels). Levels unlock ingredients and make recipes learnable (coins). Upgrades
are coin sinks that change play (tip jar, patience, wider minigame zones) or the look of your shop
(fairy lights, flower boxes). No rebirth.
**Tier 2 expansion** (550 coins, Lv 3) adds a patio with 2 tables and lets 2 customers queue — the
first big savings goal, pinned at the top of Upgrades. **Decorate** offers 8 colour themes
(Classic free, others 250–550 coins, Lv 2–6): buy once, switch freely, cosmetic only.
Customers form a line; only the front customer's patience counts down, and a customer who runs
out of patience simply leaves (no penalty).

## 0.5.0 additions (spec §7, §15, §16)
- **28 recipes** in four book sections: 6 starter, 8 intermediate, 8 advanced, and 6 secret signature drinks.
- **Recipe mastery:** Bronze / Silver / Gold at 5 / 15 / 40 serves of a drink. Each tier gives one-time coins and a small permanent bonus on that drink.
- **Collections:** serve every recipe in a section once to earn a title and coins.
- **Daily special:** one drink per shop per day, +50% coins and XP, ordered more often, starred on the chalkboard.
- **Perfect streak:** 3+ perfect cups in a row add +10% per cup (up to +50%). Rewards skill and never punishes (a miss just resets it).
- **Personal best:** fastest 2+ star serve per recipe, shown in the book. It never lowers rewards.

## Out of scope for Phase 1 (by design)
Garden, rush hour, festivals, Tier 3+, furniture placement, gifting/trading, arcade.
District storefronts in the village are labelled "Opening soon!".
