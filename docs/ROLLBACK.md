# Rollback instructions

Nothing has been published to Roblox, so "rollback" means going back to an earlier **source** version and
rebuilding the place file. No production experience or player data is involved.

| Version | Where it lives |
|---|---|
| 0.7.2 (dev) | `main` (see RELEASE_MANIFEST.json for the commit) |
| 0.7.1 (dev) | commit `0b8e7cf` on `main` |
| 0.7.0-rc1 | branch `release/v0.7.0-rc1` on GitHub (see RELEASE_MANIFEST.json for the commit) |
| 0.7.0-dev | commit f9559d8 on `main` (staff + Tier 3 only) |
| 0.6.0 (dev) | `main` and branch `release/v0.6.0-dev` (commit 9cb1578) on GitHub (kevinnngoo/Boba_Brew) |
| 0.5.0 (dev) | branch `release/v0.5.0` (commit 3e39aaa). The `v0.5.0` tag exists locally only; the git proxy refused tag pushes. |

## Go back to 0.5.0 locally (non-destructive)
```sh
git fetch origin release/v0.5.0
git switch -c rollback-0.5.0 origin/release/v0.5.0
rojo build default.project.json -o BobaBaristaSimulator_v0.5.0-dev.rbxlx
```
Open that file in Studio. `main` is untouched.

## Revert 0.6.0 on main (keeps history; only with the owner's go-ahead)
```sh
git switch main
git revert --no-edit 3e39aaa..HEAD   # one revert commit per 0.6.0 commit, newest first
```
Don't `git reset --hard` or force-push `main`. Both are destructive and need explicit approval.

## Go back to 0.7.0-dev or 0.6.0 locally (non-destructive)
```sh
git switch -c rollback-0.7.0-dev f9559d8      # or: git fetch origin release/v0.6.0-dev && git switch -c rollback-0.6.0 origin/release/v0.6.0-dev
rojo build default.project.json -o BobaBaristaSimulator_rollback.rbxlx
```

## If a single rc1 feature misbehaves in Studio
- **Rush hour:** remove `"EventService"` from the order list in `src/server/init.server.luau`. No events start,
  rewards stay normal, and the "Start rush hour" test tool just reports that it can't start one.
- **Leaderboard:** remove `"PlazaService"` from the same list. The board keeps its placeholder text.
- **Journal:** the rewards are inside OrderService. To pause them, set the `Levels` coins/gift/title/photo
  fields in `Config/Journal.luau` to nil. Counting continues and nothing is lost.
- **8 plots:** go back to the 6 entries in `PLOT_POS` (WorldService). Saves don't store plot ids.

## If the 0.7.1 Cozy rating misbehaves
- Set `TipPerLevel = 0` and `PatiencePerLevel = 0` in `src/shared/Config/Cozy.luau` to remove its effect.
  The card still shows the rating.
- Set `RemarkChance = 0` to silence guest remarks.
- Outside paint: remove `accent` and `roof` from `Finishes` in `Config/Furniture.luau`. Saved choices are then
  ignored, and the theme colours return.
- 0.7.1 only adds `finish.accent` and `finish.roof` to saves. Older servers keep them untouched.

## If 0.7.2 menu choice or cup designs misbehave
- Menu: set `Menu.Min` very high (e.g. 99) in `Config/Menu.luau`. Nothing can be taken off, and
  `menuRecipes` returns every drink if the saved list would leave none.
- Favourite tip / Focused XP: set `FavoriteTip = 0` / `FocusXpBonus = 0`.
- Cups: remove the sleeve by passing no design, i.e. make `OrderService.cupDesign` return nil. Saves keep
  their cups.

## Save data (0.7.0-rc1)
rc1 only adds fields (`journal`, `hints`, `titles`, `photos`, `staffWork`, `stats.rushes`). An older server keeps
them untouched, and furniture on the new staff lane simply goes back to storage. Rolling back loses no coins.

## Save data
0.6.0 only **adds** save fields (`furniture`, `finish`, `cafeName`, `settings.ambience`). It does not change
`DataSchema.Version`, so a 0.5.0 server reads 0.6.0 saves and keeps the extra fields untouched (unknown keys
are preserved). Rolling back loses no coins, XP or recipes. Furniture simply isn't shown until 0.6.0 returns.

## If a single 0.6.0 feature misbehaves in Studio
- **Rain or day/night:** remove `"AtmosphereService"` from the order list in `src/server/init.server.luau`. Lighting
  stays at the old fixed afternoon (15:12), and the client simply sees no rain.
- **Decorating:** remove `"FurnitureService"` from the same list. The Decor remote stays unanswered, and Decorate
  shows "Couldn't reach the server". Saved furniture is kept.
- **Recipe Lab:** delete the `lab = "ShakeSeal"` line in `OrderService`'s `STATION_FOR`. The button then gets
  "unknown_action".
- **One bad sound:** set its `id = ""` in `src/shared/Config/Audio.luau`. Empty IDs are skipped silently.
