# MVP A Status — 2026-05-09 / 2026-05-10

Phase 1 (slim) of the AW pivot is complete. The game now boots directly into
`Mission01` (a `MissionDef` authored with the full Phase-1.5 schema) via the new
scene router and `MissionAdapter`. The existing `BattleScene` runs unchanged.

## What works

- Boot → Mission01 → BattleScene → ResultScreen → quit flow is wired end-to-end.
- Render loop runs cleanly with the slim `Game.hx` (`hl haxecraft.hl` boots into
  the battle scene without exceptions; verified via short-launch smoke test).
- New `MissionDef` test suite passes (17 assertions across 8 tests via
  `test_mission.hxml`, runs under HL).

## Phase 1 deliberate limitations (Phase 1.5 will lift)

- Mission01's authored 12×8 map is ignored — battle plays on `BattleGrid.W=24, H=16`.
- Mission01's authored terrain grid is ignored — `BattleScene.seedTerrain` randomizes.
- Mission01's authored unit positions are ignored — `BattleScene.deploy` places along columns 0/1 vs W-2/W-1.
- Mission01's per-unit HP / ammo / provisions are ignored — units start at full.
- `MissionResult.turnsTaken` is hardcoded to `1` (the battle scene doesn't expose elapsed turns yet).

## What's still on disk but unused (Phase 2 will delete)

The slim `Game.hx` no longer references the strategic-layer code, but the files remain compilable on disk. Phase 2 deletes them once the campaign-map shell needs the space:

- All `src/game/exploration/*` (Hero, World, AdventureMap, Town, Mine, etc.)
- `src/game/render/AdventureRenderer.hx`, `MapObjectRenderer.hx`
- `src/game/screen/TownScreen.hx`, `LevelUpScreen.hx`, `TitleMenu.hx`
- `src/game/core/TurnManager.hx`, `GameState.hx`, `Player.hx`, `Resources.hx`
- `src/game/combat/CombatDirector.hx`
- `src/game/SaveLoad.hx`

## Pre-existing test failures (NOT introduced by this work)

Two test runners were already failing on `master` before this branch began. Verified by checking out the pre-Task-9 commit and re-running.

- `test_tactical.hxml`: `TacticalDamageModelTest.hx` references `TerrainProfile.mountain`, which no longer exists in `TerrainProfile.hx` (only `plain`, `road`, `woods`, `rough`, `water`, `shoal`, `river`, `bridge` are present).
- `test_scene_targeting.hxml`: catapult stationary-targeting regression (pre-existing).

These should be cleaned up in a separate maintenance pass.

## Phase 1.5 follow-ups

- Make `BattleGrid.W` / `H` instance fields, update callsites.
- Add a pre-placement path to `BattleScene` (skip `seedTerrain` / `deploy` if mission data provided).
- Honor Mission01's 12×8 authored layout, terrain, and unit positions.
- Track elapsed turns in `BattleScene` and surface to `MissionResult`.
- Fix the two pre-existing test failures.

## Phase 2 follow-ups (campaign map)

- Delete dead-weight files listed above.
- Move `Pathfinder` / `MapTile` / `MapObject` to `src/game/util/`.
- Cannibalize `AdventureRenderer` → `CampaignRenderer`.
- Add `MainMenuScene`, `CampaignMapScene`, 2-node campaign.

## Implementation notes — deviations from the original plan

A few small adjustments were made during execution; recorded here so future readers don't go hunting:

1. **`MissionDef.build()` deep-copies `ownedTiles`.** The plan had `s.ownedTiles.copy()` (shallow), which leaks shared `{x:Int, y:Int}` struct references. Code review caught this; fixed in commit `95e71f2`.
2. **Test runner uses HL bytecode, not `--interp`.** The original plan template used `--interp` (mirroring `test_tactical.hxml`), but `MissionAdapter` transitively imports the Heaps graphics chain (`CombatRequest → Hero → TerrainSprites → SpriteRegistry`), which `--interp` cannot compile. Switched to the `-hl /tmp/...` pattern used by `test_scene_targeting.hxml`. Commit `6f29871`.
3. **Slim `Game.hx` retained `mago3` TTF load + `TerrainSprites.init` + `Creatures.init` + `Tile.grass.spriteId` assignment.** The plan template undercounted the bootstrap that `BattleRenderer` needs. Without `TerrainSprites.init`, the metatile registry is empty and the first render frame throws on `COMBAT_TREE_ALT`. Fixed in commit `cd41e0b`.

## Branch state

Branch `aw-pivot-mvp-a` is 13 commits ahead of `master`. Ready for manual playthrough verification, then merge.
