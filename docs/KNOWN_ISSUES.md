# Known Issues & Limitations

## Verification gaps (most important)
- **Never run in Roblox Studio.** Developed in a cloud container without Studio or Studio MCP tools.
  Code compiles, unit tests and headless smoke tests pass, but real rendering, input, replication,
  DataStores, ProximityPrompts and visual proportions are unverified. Expect a round of fixes after B-tests.
- No strict type-check run (luau-analyze unavailable here). Run Luau LSP/`luau-analyze` locally.

## Gameplay / content
- One customer at a time per shop (queue planned for Phase 2).
- NPCs walk straight lines between waypoints (by design); they pass through props without collision.
- Seated customers are approximated (lowered root), no sit animation.
- No audio until asset IDs are supplied; the game is silent today.
- District storefronts ("Ingredient Market", "Decor & Furniture") and the garden patch are decorative, labelled "soon".
- Minigame quality is client-reported (clamped, min-duration enforced); a cheater can always get the 3rd star (~+30% coins).
- Economy: big-ticket purchases arrive later than the 20–40 min target; max level reachable in ~2 h by skilled players.

## Technical
- `StreamingEnabled` is off for the slice; revisit if the world grows.
- Analytics custom fields use AnalyticsService; confirm events appear in the Creator Dashboard after publishing.
