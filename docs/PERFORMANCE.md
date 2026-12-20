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

## To measure in Studio (owner)
1. Furnish every café to 40 pieces (Studio test tools → +1,000 coins; buy and place), then turn on rain and night.
2. Device emulator → iPhone SE. Open the MicroProfiler (Ctrl+F6) and note the frame time for 60 s while
   walking the plaza.
3. Developer Console → Memory: note PlaceMemory and the Sound total.
4. Server → Stats: heartbeat with 6 test players (Team Test).
Record the numbers in the table below.

| Date | Device | FPS | Memory | Notes |
|---|---|---|---|---|
| — | — | not measured yet | — | — |
