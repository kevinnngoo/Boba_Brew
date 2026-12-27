# Known Issues & Limitations



## 0.7.2 (dev)
- Not Studio-tested (B80–B83). Sleeve sizes are set so the band sits 0.04 studs outside the cup wall; check
  for z-fighting on real devices.
- Bao (Junior Barista) makes drinks from the same menu, so a Focused menu also focuses Bao.
## 0.7.1 (dev)
- Nothing new is Studio-tested (B75–B79).
- The economy sim doesn't model decorating spend or the cozy tip (+1 to +5 coins on good drinks). The bot
  playtest reached Snug/Charming (+2/+3) in 90 minutes with casual decorating, which keeps the effect small.
- The Coziest Cafés list ranks by points; ties go alphabetically.
- The second awning stripe keeps the theme's light colour (only the accent stripe is repainted), by design so the
  stripes stay visible.
## 0.7.0-rc1
- **No part of 0.7.0 has run in Roblox Studio.** That includes staff, the journal, rush hour, the 8 plots and
  the plaza. There is no Studio, Studio MCP server or attached computer in the build environment. Use
  [FRIENDS_PLAYTEST.md](FRIENDS_PLAYTEST.md) and TESTING.md B53–B74.
- **Server size:** set it to 8 in Game Settings → Places. A 9th player is kicked with "This village is full!".
- **Leaderboard is server-local** (players currently here, drinks served). There is no global leaderboard yet.
- **Festival stage** is decorative ("coming soon"). Only rush hour is a live event.
- **Journal portraits** are simple drawn faces, not avatar thumbnails.
- **Journal "photos"** are a saved flag and a 📸 mark only; there is no photo gallery yet.
- **Rush hour is per player and not saved.** Rejoining restarts the event clock, so the first rush comes after
  5 more active minutes.
- **Staff mastery** is designed (EMPLOYEES.md) but not built. Work counters already save.
- **Ingredient Market** only lets you browse. Ingredients are still free once unlocked.
- **Previews:** in the three.js preview renders, emoji show as boxes or are missing. That's the preview
  renderer, not Roblox.
- **Bao's guests** count toward the journal and the leaderboard, so an owner who keeps playing reaches Best
  Friends a little faster with Bao hired. This is intended.

## Verification gaps (most important)
- **0.5.0 and 0.6.0 have not been run in Roblox Studio.** They were built in a cloud container with no Studio,
  no Studio MCP server and no attached computer. The owner playtested 0.4.1 (fixed in 0.4.2). Rendering, sound,
  input, physics, replication, DataStores and text filtering are verified only by the headless suite. See
  TESTING section B (B30–B52). The 30-minute fresh-session test (B52) has not been run.

- No strict type-check run (luau-analyze unavailable here). Run Luau LSP/`luau-analyze` locally.

## Gameplay / content
- The daily special switches at UTC midnight. A shop's chalkboard redraws with the next customer, not exactly at midnight.
- The perfect streak is per session (not saved), so leaving the game resets it. This is by design, to avoid "don't log off" pressure.
- No ingredient stock: unlocked ingredients are unlimited (deliberate, see SPEC_STATUS "no ingredient stock yet").
- Line length is 1 / 2 / 3 by tier (+1 during rush hour from Tier 2).
- NPCs walk straight lines between waypoints (by design); they pass through props without collision.
- Seated customers are approximated (lowered root), no sit animation.
- The garden patch is decorative. The plaza buildings are real since 0.7.0-rc1. The festival stage says "coming soon".
- Minigame quality is client-reported (clamped, min-duration enforced); a cheater can always get the 3rd star (~+30% coins).
- Economy: players who always buy the cheapest item first never save for Tier 2 (the sim's "cheapest"
  policy). The Upgrades screen pins Expand at the top as a goal, but real behaviour is unmeasured.
- Casual income (~12 coins/min) rests on assumed drink times; recheck after the first playtest.
- Shop themes recolour walls/floor/trim/roof/awning; floor/wall finishes override just those two roles.

## 0.7.0 specifics (staff + Tier 3)
- **Staff walk through things.** Theo walks in straight lines (post → past the end of the queue → beside the
  seat), like customers do. He can pass through furniture placed in the yard. NPCs don't collide, so nobody gets
  stuck, but it may look odd.
- **The helped guest leaves the line mid-queue.** Bao only takes a guest standing still at spot 2. The guest steps
  sideways to the pickup mat (x = 5.5), passing about 4 studs from the guest at the counter.
- **Staff idle animation is just a hop** (Bao hops every 3 s while "shaking"). There are no arm animations or cup
  in hand yet.
- **Three speech bubbles can be up at once** at the counter (guest greeting, Mika's greeting, Bao). Check that
  they read well in Studio.
- **Helper income** is about 6–7 🪙 per ~40 s while you play (starter recipes, 45 % share). The simulator assumes
  a steady stream. Real numbers depend on how often there is a second guest in line.
- **Server seat tips need a free seat.** A guest who takes their drink to go (patio full) leaves no tip.
- Staff are tied to a shop tier. A saved hire never disappears, but staff only work at or above their tier.
  Tiers can't go down today, so this only matters if a save is edited by hand.
- Not built yet (rest of 0.7): customer journal, regulars, rush hour, 8 plots, plaza buildings.

## 0.6.0 specifics (check these first in Studio)
- **Sounds:** none of the 41 have been listened to (17 are new in 0.6.0). Volumes come from measured loudness.
  The rain bed and café murmur are long loops; check that they loop without an audible seam.
- **Rain look:** the drops use Roblox's built-in sparkle texture, stretched with `Squash` into streaks. If they
  read as sparkles, swap `emitter.Texture` in `Controllers/Atmosphere.luau` for a rain texture you own.
- **Text filtering:** in Studio, `TextService` may not filter (or may refuse); real filtering needs a published
  test place. Names are never shown unfiltered: if filtering fails, the default "<name>'s Boba" sign shows.
- **Yard furniture past the patio** (more than about 24 studs in front of the shop) sits on the shared stone street
  in front of the café. Other players can walk around it, and customer paths stay clear. If it looks wrong, shrink
  the yard zone in `Config/CafeLayout.luau` (the unit test checks every item still fits somewhere).
- Furniture can't be sat on (decor only). Customers keep using the built-in seats.
- The apron is a welded part sized for R15/R6 torsos. Avatars with unusual body scales may clip.
- The decor bar shrinks to fit beside the stat pills on phones (~0.84×). Buttons stay above about 47 px on screen.
- The placement ghost uses a `Highlight`. Roblox allows a limited number at once; only one is used here.
- Not built (moved to 0.7+): 8 plots, plaza buildings, cup designs, employees, customer journal and regulars,
  rush hour, multiplayer features.

## Technical
- Preview renders (`docs/preview`) are approximations: no Roblox lighting, textures, fonts, bubbles or UI.
  From the barista spot, customers' faces sit just above the counter top — check the feel in Studio.
- HUD layout is verified only by a geometric test with **estimated** text heights and reserved zones
  approximating Roblox's thumbstick (260×200 px phone / 330×260 tablet), jump button (120/170 px) and
  chat window (430×250 px). Real sizes vary by Roblox version — confirm in the Device Emulator and on a phone.
- Hiding the touch controls while a station panel is open (`GuiService.TouchControlsEnabled`) is untested
  on a real device. If it misbehaves, remove that line in `HUD.setStationOpen`; the layout does not depend on it.
- The menu row shrinks to ~75 % on the smallest phones (buttons ~50 px tall on screen, still above the 44 px guideline).
- `StreamingEnabled` is off for the slice; revisit if the world grows.
- Analytics custom fields use AnalyticsService; confirm events appear in the Creator Dashboard after publishing.
