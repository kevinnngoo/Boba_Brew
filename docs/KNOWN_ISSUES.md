# Known Issues & Limitations

## Verification gaps (most important)
- **0.5.0 and 0.6.0 have not been run in Roblox Studio.** They were built in a cloud container with no Studio,
  no Studio MCP server and no attached computer. The owner playtested 0.4.1 (fixed in 0.4.2). Rendering, sound,
  input, physics, replication, DataStores and text filtering are verified only by the headless suite. See
  TESTING section B (B30–B52). The 30-minute fresh-session test (B52) has not been run.

- No strict type-check run (luau-analyze unavailable here). Run Luau LSP/`luau-analyze` locally.

## Gameplay / content
- 6 café plots; the spec asks for 8 (moved to 0.7 with the plaza buildings).
- The daily special switches at UTC midnight. A shop's chalkboard redraws with the next customer, not exactly at midnight.
- The perfect streak is per session (not saved), so leaving the game resets it. This is by design, to avoid "don't log off" pressure.
- No ingredient stock: unlocked ingredients are unlimited (deliberate, see SPEC_STATUS "no ingredient stock yet").
- Line length is 1 (Tier 1) or 2 (Tier 2); no Tier 3 yet.
- NPCs walk straight lines between waypoints (by design); they pass through props without collision.
- Seated customers are approximated (lowered root), no sit animation.
- District storefronts ("Ingredient Market", "Decor & Furniture") and the garden patch are decorative, labelled "soon".
- Minigame quality is client-reported (clamped, min-duration enforced); a cheater can always get the 3rd star (~+30% coins).
- Economy: players who always buy the cheapest item first never save for Tier 2 (the sim's "cheapest"
  policy). The Upgrades screen pins Expand at the top as a goal, but real behaviour is unmeasured.
- Casual income (~12 coins/min) rests on assumed drink times; recheck after the first playtest.
- Shop themes recolour walls/floor/trim/roof/awning; floor/wall finishes override just those two roles.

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
