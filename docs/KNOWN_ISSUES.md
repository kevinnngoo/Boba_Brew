# Known Issues & Limitations

## Verification gaps (most important)
- **0.5.0 has not been run in Roblox Studio.** It was developed in a cloud container without Studio. The owner
  playtested 0.4.1 (fixed in 0.4.2). For 0.5.0, rendering, input, replication, DataStores and the new menus are
  verified only by the headless suite. See TESTING section B (B30–B34).
- Figma variables still hold the old InkSoft and BrownSugar values (darkened in code in 0.5.0 for contrast).
- No strict type-check run (luau-analyze unavailable here). Run Luau LSP/`luau-analyze` locally.

## Gameplay / content
- 6 café plots; the spec asks for 8 (planned for 0.6.0 along with the plaza buildings).
- The daily special switches at UTC midnight. A shop's chalkboard redraws with the next customer, not exactly at midnight.
- The perfect streak is per session (not saved), so leaving the game resets it. This is by design, to avoid "don't log off" pressure.
- No ingredient stock: unlocked ingredients are unlimited (deliberate, see SPEC_STATUS "no ingredient stock yet").
- Line length is 1 (Tier 1) or 2 (Tier 2); no Tier 3 yet.
- NPCs walk straight lines between waypoints (by design); they pass through props without collision.
- Seated customers are approximated (lowered root), no sit animation.
- Audio is wired up (16 effects, 6-track playlist, birds ambience) but **nobody has listened to it yet**;
  volumes come from measured loudness. Expect to swap a few effects after the first listen.
- District storefronts ("Ingredient Market", "Decor & Furniture") and the garden patch are decorative, labelled "soon".
- Minigame quality is client-reported (clamped, min-duration enforced); a cheater can always get the 3rd star (~+30% coins).
- Economy: players who always buy the cheapest item first never save for Tier 2 (the sim's "cheapest"
  policy). The Upgrades screen pins Expand at the top as a goal, but real behaviour is unmeasured.
- Casual income (~12 coins/min) rests on assumed drink times; recheck after the first playtest.
- Shop themes recolour walls/floor/trim/roof/awning only; no furniture variants yet.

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
