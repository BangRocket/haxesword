# Advance-Wars-Style Pivot — Design

## Context

The codebase carries two layers from earlier directions:

- A HoMM-inspired exploration layer: heroes walking a world map, towns producing armies, mines yielding resources, wandering stacks to fight.
- An Advance-Wars-style tactical battle scene with a fantasy-native combat model (Cavalry, Catapult, Trebuchet, Doctrine, Weather), already mechanically equivalent to AW1.

The pivot drops the strategic exploration layer entirely and reshapes the game as a series of tactical battles connected by a branching campaign map. The battle scene is the centerpiece; everything else is a thin shell around it.

This spec covers the architectural pivot only. The combat model itself (already designed and partly implemented in `docs/superpowers/specs/2026-05-05-aw-combat-system-design.md` and the canonical `docs/advance_wars_combat_system_spec.md`) is unchanged by this document.

## Goals

- Replace the open-ended exploration loop with an authored campaign of tactical missions.
- Support both predeployed (fixed forces) and full-economy (production + capture) mission types using one battle engine.
- Land a single boot-direct-to-battle MVP first; layer the campaign-map shell after.
- Keep the existing battle scene as the integration target — its public contract does not change.
- Repurpose useful exploration-layer code (tile/pathfinding primitives, map renderer); delete the rest.

## Non-Goals

- Hot-seat or networked multiplayer.
- Commanders / CO Powers (deferred indefinitely).
- Persistent unit carry-over between missions.
- Ranking / scoring beyond pass-fail.
- Procedural mission generation.
- An in-engine map editor (missions are hand-authored Haxe data initially).
- Migration of saved adventure-mode games — current saves will be invalidated.

## Decisions Summary

| # | Decision |
|---|---|
| 1 | Branching campaign map (mission node graph) |
| 2 | Hybrid mission types: predeployed default, some full-economy |
| 3 | Pure fantasy theme (no faction-reskin layer) |
| 4 | No Commanders for now |
| 5 | Mission completion = unlock only; no carry-over |
| 6 | Single-player vs AI only |
| 7 | Variable map size up to ~30×20; camera + minimap |
| 8 | Keep generic primitives, repurpose AdventureMap/Renderer, delete strategic systems |
| 9 | MVP order: A — single boot-direct mission, then B — 2-node campaign |
| 10 | Transition strategy: strangler fig (build new alongside, cut as new replaces old) |
| 11 | Phase 1 ships against the existing fixed-size `BattleGrid` (24×16) and existing random terrain seeding. Variable map size, pre-authored terrain, and per-unit placement land in Phase 1.5 (between MVP A and the campaign map). |

## Architecture

### Top-level scene state machine

`Game.hx` is replaced by a thin **scene router** that owns the active scene and swaps it on transitions.

```
Boot
  └─ MainMenu                         (Phase 2+)
       └─ CampaignMap                 (Phase 2+; node graph)
            └─ MissionBriefing        (Phase 2+; may fold into CampaignMap)
                 └─ BattleScene       (existing combat code)
                      └─ ResultScreen (win/lose; → CampaignMap or Menu)
```

For Phase 1 (MVP A), the only path is `Boot → BattleScene → ResultScreen → quit`. Phase 2 onward, `Boot` defaults to `MainMenu`.

### Components

- `src/game/Scene.hx` — minimal interface `{ tick, render, dispose }`. Existing `BattleScene` already conforms.
- `src/game/SceneTransition.hx` — typed enum: `ToBattle(missionDef)`, `ToCampaign(campaignState)`, `ToMenu`, `Quit`.
- `src/game/Game.hx` — slim router (~50 LOC). Owns the active `Scene`, applies transitions, owns `CampaignState`.
- Each scene owns its own input handler. No shared input router across scenes.

### Mission entry contract

The existing `BattleScene` consumes a `CombatRequest`. A new adapter `MissionDef → CombatRequest` is added so the battle scene's contract is unchanged. The adapter lives at the campaign-side boundary; the battle code does not learn about `MissionDef`.

On battle completion, `BattleScene` emits a `MissionResult { won:Bool, turnsTaken:Int, unitsLost:Int }`. The router routes this to `ResultScreen`, then back to `CampaignMap` (or `MainMenu` in Phase 1).

## Mission Data Model

A `MissionDef` is the static authored data for one battle. Hardcoded as Haxe initially; JSON authoring is deferred until there are 5+ missions and the schema is stable.

### Files

- `src/game/campaign/MissionDef.hx` — type definition.
- `src/game/campaign/SideDef.hx` — per-side configuration.
- `src/game/campaign/VictoryCondition.hx` — `Rout | CaptureHQ | TurnLimitSurvive(n) | …`
- `src/game/campaign/EconomyConfig.hx` — null on predeployed, populated on economy missions.
- `src/game/campaign/Missions.hx` — registry mapping mission ids to defs.
- `src/game/campaign/missions/Mission01.hx`, `Mission02.hx`, … — one file per mission.

### Shape

```haxe
class MissionDef {
  public var id:String;
  public var displayName:String;
  public var briefing:String;
  public var mapWidth:Int;                       // cells (Phase 1.5+)
  public var mapHeight:Int;                      // cells (Phase 1.5+)
  public var terrain:Array<Array<TerrainKind>>;  // [y][x]; Phase 1.5+
  public var legacyTerrain:TerrainType;          // Phase 1: single-bucket fallback consumed by BattleScene.baseTerrainFor
  public var sides:Array<SideDef>;               // 0 = player, 1+ = AI
  public var victory:VictoryCondition;
  public var economy:Null<EconomyConfig>;        // null = predeployed
  public var aiHint:AiPersonality;
}
```

`SideDef` carries pre-placed units (each with type, x, y, hp, ammo, provisions), and (economy-only) starting funds plus owned property tiles.

`MissionDef.build()` returns a fresh `MissionState` (mutable battle-time data). The router invokes `MissionDef → CombatRequest → BattleScene`. `MissionState` lives at the boundary; battle code interacts with it via the existing `BattleGrid` / `BattleUnit` types.

### Phase staging

The full type above is the eventual shape. Phase 1 honors a subset; Phase 1.5 honors the rest:

- **Phase 1 (MVP A) honors:** `id`, `displayName`, `briefing`, `sides[].id`, `sides[].isAi`, `sides[].units[].unitType` (used to derive a `Creature` via the inverse of `TacticalUnitMapping`), `sides[].units[]` count (each `UnitPlacement` becomes one `CreatureStack`; the stack's `count` is read from a new `UnitPlacement.count` field with a sensible default), `victory`, `aiHint`, `legacyTerrain`. Position fields (`x`, `y`), `hp`, `ammo`, `provisions`, `mapWidth`, `mapHeight`, and the rich `terrain` grid are **carried in the type but ignored at the adapter boundary** — the adapter emits an `Army` of `CreatureStack`s and lets the existing `BattleScene` deploy them along its standard columns and seed terrain randomly.
- **Phase 1.5 honors the rest:** `BattleScene` gains a pre-placement path (skip `seedTerrain` if mission terrain provided; skip `deploy` if pre-placed units provided). `BattleGrid` becomes variable-sized. `mapWidth`/`mapHeight` and per-unit `x`/`y`/`hp`/`ammo`/`provisions` start affecting the actual battle.

Mission01's authored data should populate the full set from day one (it's just data); Phase 1's adapter ignores the position/HP/ammo fields without complaint, so Mission01's authoring stays forward-compatible with Phase 1.5.

### Predeployed vs economy

Both flavors share one `MissionDef` type. The discriminator is whether `economy` is null:

- **Predeployed:** all units pre-placed; `economy == null`. Win on `Rout` or `TurnLimitSurvive`.
- **Economy:** factories produce units per turn from accruing funds; capture-able tiles flip ownership. AI must understand production. Win typically on `CaptureHQ` or `Rout`.

The economy module is **not** built in Phase 1 — `economy` is always `null` until Phase 4. The field exists from the start so the type doesn't need to change later.

## Campaign Map

A node graph where each node points to a mission. Repurposes `AdventureMap` + `AdventureRenderer` as the rendering shell; the underlying data is a graph, not a free-roam world.

### Data

```haxe
class CampaignNode {
  public var id:String;                // matches a MissionDef id
  public var displayX:Int;             // pixel position on campaign map
  public var displayY:Int;
  public var prereqs:Array<String>;    // node ids that must be completed
  public var blockedBy:Array<String>;  // mutually-exclusive nodes
}

class CampaignDef {
  public var nodes:Array<CampaignNode>;
  public var startNodeIds:Array<String>;       // available from start
  public var background:CampaignBackground;    // tile/sprite data for renderer
}

class CampaignState {  // mutable, persisted (Phase 5)
  public var completed:Set<String>;
}
```

### Unlock rules

- A node is **available** if all `prereqs` are in `CampaignState.completed` AND no node listed in `blockedBy` is in `completed`.
- A node is **complete** if its id is in `CampaignState.completed`.
- Branching = node A and node B share a prereq P, and each lists the other in `blockedBy`. Completing one permanently bars the other.

### Rendering and flow

- Background is a decorative tile map rendered by the repurposed `AdventureRenderer` → `CampaignRenderer`.
- Nodes are drawn on top as sprites with locked/available/complete visual states.
- Selection is cursor-based (keyboard or mouse). No walking-around hero — node selection is a teleport.
- Briefing panel uses the new `Chrome` panels.
- Player picks an available node → confirm → router transitions to `BattleScene` with that mission's `MissionDef`.
- On winning return: mark node complete; return to `CampaignMap`.
- On losing return: do not mark complete; return to `CampaignMap`.

## Code Disposition

### Delete

| File | Reason |
|---|---|
| `src/game/exploration/Hero.hx` | No free-roam protagonist. |
| `src/game/exploration/HeroMovementController.hx` | Same. |
| `src/game/exploration/Town.hx` | HoMM3 town economy; replaced by per-mission factories. |
| `src/game/exploration/Mine.hx` | Strategic resource node. |
| `src/game/exploration/WanderingStack.hx` | Roaming encounter. |
| `src/game/exploration/StrategyAI.hx` | Strategic-layer AI. |
| `src/game/exploration/ResourcePile.hx` | Strategic resource. |
| `src/game/exploration/Faction.hx` | HoMM-style faction concept. |
| `src/game/exploration/DwellingState.hx` | Town production. |
| `src/game/exploration/StairLink.hx` | Multi-level adventure. |
| `src/game/exploration/AdventureInputController.hx` | Free-roam input. |
| `src/game/exploration/DemoWorldBuilder.hx` | Demo for old layer. |
| `src/game/exploration/World.hx` | Top-level adventure world. |
| `src/game/screen/LevelUpScreen.hx` | No hero leveling. |
| `src/game/screen/TownScreen.hx` (if present) | No towns. |
| `src/game/core/TurnManager.hx` | Adventure-mode turn flow; campaign map has no turns. |
| `src/game/render/AdventureRenderer.hx` | Cannibalized into `CampaignRenderer`, then deleted. |
| `src/game/exploration/AdventureMap.hx` | Cannibalized into `CampaignMap` data, then deleted. |

### Keep (move to `src/game/util/`)

- `Pathfinder.hx` — generic A*; useful for AI movement in battles.
- `MapTile.hx`, `MapObject.hx` — generic tile primitives.
- `Fog.hx` — keep if used by `BattleVisibility`; otherwise delete during Phase 1.

### Rewrite

- `src/game/SaveLoad.hx` — current implementation serializes adventure state. Rewrite for `CampaignState` (Phase 5; in-memory stub for Phase 1–4).
- `src/game/Game.hx` — replace with thin scene router (~50 LOC).

### New (Phase 1 — MVP A)

- `src/game/Scene.hx`
- `src/game/SceneTransition.hx`
- `src/game/scenes/BootScene.hx`
- `src/game/scenes/ResultScreen.hx`
- `src/game/campaign/MissionDef.hx`, `SideDef.hx`, `VictoryCondition.hx`, `EconomyConfig.hx` (stub)
- `src/game/campaign/MissionState.hx`
- `src/game/campaign/Missions.hx` (registry)
- `src/game/campaign/missions/Mission01.hx`

### New (Phase 2+ — MVP B onward)

- `src/game/scenes/MainMenuScene.hx`
- `src/game/scenes/CampaignMapScene.hx`
- `src/game/scenes/MissionBriefingScene.hx` (or fold into CampaignMapScene)
- `src/game/campaign/CampaignDef.hx`, `CampaignNode.hx`, `CampaignState.hx`
- `src/game/campaign/CampaignRenderer.hx`
- `src/game/campaign/Campaigns.hx` + first campaign in `src/game/campaign/campaigns/`

## Rollout Phases

### Phase 1 — MVP A: one boot-direct mission (slim)

Goal: launch app → land in a battle authored as `Mission01` → play it → see win/lose screen → quit. Phase 1 ships against the **existing** `BattleGrid` (fixed 24×16) and the **existing** random terrain seeding. Mission01's data may include rich placements/terrain, but Phase 1's adapter ignores them; the existing `deploy()` and `seedTerrain()` paths stay intact.

1. Add `Scene` interface and `SceneTransition` enum.
2. Replace `Game.hx` with thin router; minimal `BootScene` and `ResultScreen`.
3. Add `MissionDef` family + `Mission01.hx`. Author the data with the full eventual schema (positions, HP, ammo, terrain grid) — Phase 1 ignores those fields without complaint.
4. `MissionDef → CombatRequest` adapter that emits an `Army` of `CreatureStack`s (one stack per `UnitPlacement`, creature derived via inverse of `TacticalUnitMapping`, count from `UnitPlacement.count` with a default). Existing `BattleScene` runs unchanged.
5. Defer all of §Code Disposition's deletions to Phase 2 unless a deletion is required to make the build clean. The slim `Game.hx` should stop importing the dead-weight; the files themselves stay.
6. Defer the `Pathfinder` / `MapTile` / `MapObject` move to `src/game/util/` until Phase 2's deletions clear the dead-weight callers.
7. Verify existing tactical/scene tests still pass; add `MissionDef` validation tests + a `MissionAdapter` shape test.

**Exit criterion:** launch → fight → win → see win screen → any key → quit. No campaign map, no menu. No combat-engine surgery.

### Phase 1.5 — Custom map authoring

Goal: missions actually drive the battle's dimensions, terrain, and unit placement. Lands before Phase 2 because the campaign map is uninteresting if every battle is the same 24×16 random scatter.

1. Make `BattleGrid.W` / `BattleGrid.H` instance fields, not compile-time inlines. Update every callsite that reads them.
2. Add a pre-placement path to `BattleScene`: if the `CombatRequest` (or a parallel `MissionState` reference) carries pre-placed unit data, skip `deploy()`'s Army-based path. If it carries terrain, skip `seedTerrain()`'s random scatter and copy mission terrain into `grid.terrain`.
3. Update `MissionAdapter` to populate the pre-placement path when `MissionDef.mapWidth/mapHeight` and `sides[].units[].x/y` are present.
4. Update `Mission01` (already authored with the rich data) so it actually plays at its 12×8 predeployed shape.
5. Verify combat tests still pass at variable grid sizes (`TacticalDamageModelTest` and `SceneTargetingTest` should be agnostic; if they aren't, fix them).

**Exit criterion:** Mission01 plays at its authored 12×8 layout with the authored terrain and unit placements. AI behavior unchanged.

### Phase 2 — MVP B: campaign-map shell + 2 nodes

8. Delete the dead-weight from §Code Disposition (now safe — slim `Game.hx` no longer references them; Phase 1.5 didn't add new dependencies on them).
9. Move `Pathfinder` / `MapTile` / `MapObject` to `src/game/util/`, updating the surviving importers.
10. Add `MainMenuScene`, `CampaignMapScene`, `CampaignDef`/`Node`/`State`.
11. Cannibalize `AdventureRenderer` into `CampaignRenderer`; strip hero/stacks/mines drawing; keep tile + minimap render paths.
12. Author `Mission02` and a 2-node linear campaign (`Mission01 → Mission02`).
13. Implement node-completion → unlock flow.
14. Fully delete `AdventureMap`, `AdventureRenderer`, `World`. Stub `SaveLoad` for in-memory campaign state.

**Exit criterion:** main menu → campaign map → pick mission → battle → win → return to map with next mission unlocked → pick → battle → win → end.

### Phase 3 — Branching + 3rd mission

15. Add `blockedBy` plumbing.
16. Author a third mission as a branch off Mission02.
17. UI affordance for "this choice excludes the other path."

### Phase 4 — First economy mission

18. Build the economy module: factories, capture, per-turn funds, AI build priorities.
19. Author `Mission04` as the first economy mission to drive the requirements.

### Phase 5 — Persistence

20. Real `SaveLoad`: serialize `CampaignState` to disk, autosave on node completion, manual save slots.

### Phase 6 — Polish

More missions, audio, UI flourish.

Phase 1 is the only contractual milestone. Phase 2 onward is sequenced but not boxed.

## Testing

- **Existing tests stay green throughout.** `TacticalDamageModelTest`, `SceneTargetingTest` are baselines; CI must not regress them.
- **New unit tests:**
  - `MissionDef.build()` produces a valid `MissionState` (units placed in legal cells, no collisions, victory condition well-formed).
  - `CampaignState` unlock logic: prereqs satisfied, blocked-by exclusion, idempotent completion.
  - Mission outcome → campaign update is correct.
- **No automated UI/integration tests** (matches existing pattern). Manual playtest is the integration test.
- **Build verification:** `haxe build.hxml` clean at end of each phase. Focused test HXMLs (`test_tactical.hxml`, `test_scene_targeting.hxml`) stay green.

## Open Questions

- **Camera implementation.** Phase 2 introduces variable map size up to 30×20, requiring scrolling and a minimap. The existing renderer renders the whole grid; camera/scroll behavior needs prototyping during Phase 2 and may warrant its own sub-design.
- **AI difficulty.** `aiHint:AiPersonality` is in the data model but the existing `BattleAI` does not yet read it. Wiring will happen in Phase 1 or 2 as needed; the enum is forward-compatible.
- **Audio.** No decisions yet; Phase 6 territory.

## Out of Scope

These are explicitly deferred and the design must not pre-bake assumptions for them:

- Commanders / CO Powers.
- Persistent unit carry-over between missions.
- Hot-seat or networked multiplayer.
- Procedural map generation.
- In-engine mission editor.
- Mission scoring/ranking.
- Migration of any pre-pivot save data.
