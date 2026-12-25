# Performance

**What is measured here:** counts only, from building the real world on the headless mock
(`tools/preview/dump_world.luau`, `tests/smoke`). **Not measured:** FPS, memory, network and server heartbeat.
Those need Roblox Studio (MicroProfiler, Developer Console) or a real device. See TESTING.md B18 and B51.

## Counts (0.6.0, 2026-12-20)
| What | Count | Notes |
|---|---|---|
| Town + 6 cafés (tier 1, no furniture) | 1,082 parts, 26 PointLights | Hidden cosmetics (fairy lights, flower boxes, tier-2 patio) are parented only when owned. |
| Furniture catalog | 34 items, 1–7 parts each (avg 3.8), 4 with a light | All anchored, no scripts, no meshes, no textures. |
| One café fully furnished (40 pieces) | ≤ 280 parts (≈ 150 typical), ≤ 40 lights if every piece were a lamp | The cap is `Furniture.MaxPlaced`. |
| Worst case, 6 full cafés | ≈ 2,760 parts | Well inside a mobile-friendly budget for anchored, untextured parts, but unverified on a device. |
| Rain | 1 anchored part + 1 ParticleEmitter per client, ≤ 260 particles/s (≈ 86 with reduced motion) | Disabled when dry. Follows the camera every 0.2 s. |
| Day/night | 1 server loop every 0.5 s: Lighting + lamp brightness + 2 attributes | Windows change only when day/night flips. |
| Furniture rebuild | Whole café folder rebuilt per edit (≤ 280 parts) | Edits are rate limited (burst 8, 4/s). |
| Placement ghost | Rebuilt only when the snapped cell or rotation changes | One Highlight. |

## Counts (0.7.0-rc1, 2026-12-25)
| What | Count | Notes |
|---|---|---|
| Town + **8** cafés (tier 1, no furniture) + plaza buildings | **1,514 parts** (village 458, cafés 1,056 = 132 each) | Up from 1,082 with 6 cafés. Measured headless by building the real world on the mock. |
| Plaza additions | 4 shop buildings, specials board, leaderboard, stage, 4 table sets | All anchored, no scripts. 2 SurfaceGuis on the boards. |
| Worst case, 8 full cafés (40 pieces each) | ≈ 3,750 parts | Same anchored, untextured style. Unverified on a device. |
| Staff (Tier 3, all hired) | 3 NPCs × ~20 parts, 1 server loop/s per owner, tweens only | No PathfindingService. Routes are 4-leg tweens on fixed lanes. |
| Rush hour / events | 1 server loop/s over all owners (pcall per player) | Only changes a spawn multiplier and reward mods. |
| Leaderboard | 1 refresh every 15 s, ≤ 8 players | One TextLabel update. |
| Event countdown (client) | 1 coach re-render per second, only while an event runs | |

## To measure in Studio (owner)
1. Furnish every café to 40 pieces (Studio test tools → +1,000 coins; buy and place), then turn on rain and night.
2. Device emulator → iPhone SE. Open the MicroProfiler (Ctrl+F6) and note the frame time for 60 s while
   walking the plaza.
3. Developer Console → Memory: note PlaceMemory and the Sound total.
4. Server → Stats: heartbeat with **8** test players (Team Test), during a rush hour with all staff hired.
Record the numbers in the table below.

| Date | Device | FPS | Memory | Notes |
|---|---|---|---|---|
| — | — | not measured yet | — | — |
