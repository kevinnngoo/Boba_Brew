# Friends playtest checklist: 0.7.0-rc1

For the owner and 2–7 friends in **a private Studio Team Test or an unlisted test place**. Do **not** publish
the game publicly. Nothing here has been run in Studio yet (see TESTING.md, part B), so you are the first real
test.

## Before you start (owner, about 10 min)
1. Build the place file:
   `rojo build default.project.json -o BobaBaristaSimulator_v0.7.0-rc1.rbxlx`
   (or use the one sent with this release) and open it in Studio.
2. **Game Settings → Places → server size: 8.** The town has 8 cafés. A 9th player gets a friendly
   "village is full" message.
3. To keep progress between sessions: Game Settings → Security → **Enable Studio Access to API Services**.
   This uses Studio DataStores only.
4. Home → Test → Team Test (or Clients and Servers with 2–8 players). Open **View → Output** and keep it
   visible.
5. Settings (⚙) → Studio test tools are available to everyone in Studio:
   - "+1,000 coins"
   - "Level up"
   - "Tier 3 + all staff"
   - "Start rush hour"
   - "Rain on/off"
   - "Day/night"

## Everyone, first 15 minutes (fresh save)
- [ ] You spawn in the plaza, then get moved into your own café. Your name is on the sign.
- [ ] Make the first Classic Milk Tea by following the gold trail. Serving feels rewarding.
- [ ] Open 📔 **Journal**: your first guest has a portrait and the others are silhouettes.
- [ ] Walk to the plaza:
  - **Ingredient Market**, **Recipe Library**, **Furniture Showroom** and **Equipment Store** each open their
    menu when you press E or tap.
  - The **chalkboard** shows *your* daily special.
  - The **leaderboard** lists the players here (it updates every 15 s).
- [ ] Learn a recipe and buy your first upgrade.

## Mid-game (use the test tools to skip ahead)
- [ ] **Rush hour** (after ~5 min of play, or "Start rush hour"):
  - A gold banner with a countdown replaces the coach chip.
  - Upbeat music plays.
  - Guests arrive faster, and the result card shows "⚡ Rush +N".
  - The end toast says how many you served.
  - It should feel exciting, not stressful.
- [ ] **Staff** ("Tier 3 + all staff"):
  - Mika greets guests and waves.
  - Theo walks along the lane to a finished table and back. **He never walks through furniture** (place some
    on the patio first; the lane is protected).
  - Bao takes the 2nd guest to the pickup window and shakes a drink.
  - Bubbles don't overlap badly.
- [ ] **Bao anti-AFK:** stand in the plaza for 2 minutes, and Bao stops starting drinks. Come back and do
  anything (a drink, decorating, a purchase), and he starts again.
- [ ] **Regulars:** serve the same guest 8 times. They greet you with their own line, leave a loyalty tip, and
  their gift arrives: furniture in Decorate storage, or a 💌 tip in the Recipe Book.
- [ ] **VIP** (Lv 4+, rare): Duchess Dot has a gold order bubble, and the result card shows "👑 VIP +N".
- [ ] **Saving:** leave and rejoin. Coins, journal, furniture, staff and café name all come back.

## Multiplayer
- [ ] With 8 players, everyone gets a café and nobody can use another player's stations.
- [ ] You can visit each other's cafés. Staff and customers move smoothly for visitors too.
- [ ] Rush hour is per player: one friend's rush doesn't change your café.

## Phones / tablets (Studio device emulator, or a real phone in a test place)
- [ ] The bottom row has 5 buttons (Recipes, Upgrades, Decorate, Journal, Settings), all tappable and clear of
  the thumbstick and jump button.
- [ ] The Journal and Ingredient Market scroll smoothly and the text is readable.
- [ ] Frame rate feels smooth in the plaza with rain and night on (Ctrl+F6 MicroProfiler; note FPS in
  PERFORMANCE.md).

## Write down
- Anything confusing (and the minute it happened), anything boring, anything that felt like pressure.
- Any red text in Output (copy it).
- Fill in the matching rows in `docs/TESTING.md` part B (B59–B74) with ✅ / ❌ and a note.
