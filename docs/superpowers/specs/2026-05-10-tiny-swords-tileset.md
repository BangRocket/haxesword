# Tiny Swords Battle Tileset — Design

## Context

The slim MVP-A battle scene currently renders on the Minicraft-scale terrain atlas (4/8/16 px sprites, 86 named keys, single `sprites_terrain.png`). Phase 1.5 of the AW pivot will land variable map sizes and authored terrain — but that work is uninteresting if the visuals stay tiny pixel-art. This branch retargets battle terrain to the Tiny Swords asset pack at native 64×64 px, then upsizes `BattleGrid` cells to match.

Scope is **battle terrain only**. Unit sprites, UI chrome, the (soon-to-exist) campaign map, and the (currently dead) adventure renderer are out of scope. Tiny Swords ships unit and enemy art that is queued for a follow-up branch.

This spec covers the visual retarget plus the engine plumbing it forces (cell-size scaling, autotile system, camera). The combat math model stays unchanged.

## Goals

- Replace battle terrain rendering with Tiny Swords art at native 64×64 cells.
- Use Tiny Swords' canonical 9-slice layout to support edges/transitions between terrain types (grass↔cliff, grass↔water).
- Drop the 86-key Minicraft atlas in favor of a much smaller, Tiny-Swords-aligned key set.
- Upsize `BattleGrid` cells from 16 to 64 and adjust battle camera/scroll for the larger map.
- Land the Phase-2 strategic-layer deletions (already approved in the AW pivot spec) as a precondition, since the new `TerrainSprites` API will break them anyway.

## Non-Goals

- Unit sprite retargeting (separate branch).
- Adventure-map / campaign-map rendering.
- Animated water foam (deferred — Tiny Swords ships the frames, easy add later).
- 47-tile bitmask autotile (Tiny Swords' 9-slice layout doesn't need it).
- Any change to combat math, AI, or victory rules.
- HUD chrome resizing (chrome panels render on top, battle map scrolls beneath them).
- Mission01 schema changes — Phase-1 mission stays as authored; only the rendered tiles change.

## Decisions Summary

| # | Decision |
|---|---|
| 1 | Battle cell size becomes **64×64 px**, matching Tiny Swords native. |
| 2 | Terrain types: **Tiny-Swords-native set** — `grass`, `cliff`, `water-deep`, `water-shore`, `bridge`, `forest-deco`. Old types like `road` and `shoal` removed from the visual layer; `TerrainProfile` mechanical factories (`road()`, `shoal()`) stay since they're game-math, not art. |
| 3 | **Phase-2 strategic-layer deletions are a precondition** of this branch. Files in §Code Disposition of `2026-05-09-aw-pivot-design.md` get deleted before the tileset work begins. |
| 4 | Unit retargeting is **out of scope** — accept "small unit on big tile" until a follow-up branch. |
| 5 | Atlas pipeline uses **multi-atlas JSON** referencing Tiny Swords PNGs directly. No image composition tooling. PNGs are copied into `res/sprites/tiny_swords/`. |
| 6 | **9-slice autotile** for terrain edges, matching Tiny Swords' Tilemap_color1.png layout. No 47-tile bitmask. |
| 7 | Water animation deferred. Static water for this branch. |
| 8 | The 86-key legacy `terrain.json` is **replaced wholesale**. New atlas defines ~15-20 sprite keys aligned to Tiny Swords structure. |
| 9 | Branch off `aw-pivot-mvp-a`, not `master`, so MVP-A scaffolding is in place when this lands. |

## Phase 0 — Strategic-Layer Cleanup (precondition)

Before any tileset work, delete the files queued in `docs/superpowers/specs/2026-05-09-aw-pivot-design.md` §Code Disposition (Delete column). The slim `Game.hx` already does not import these; they remain on disk only because the AW-pivot spec deferred deletion to "Phase 2." This branch *is* effectively starting Phase 2 (alongside the visual retarget), so the deletions land here.

**Files to delete in Phase 0:**

```
src/game/exploration/Hero.hx
src/game/exploration/HeroMovementController.hx
src/game/exploration/Town.hx
src/game/exploration/Mine.hx
src/game/exploration/WanderingStack.hx
src/game/exploration/StrategyAI.hx
src/game/exploration/ResourcePile.hx
src/game/exploration/Faction.hx
src/game/exploration/DwellingState.hx
src/game/exploration/StairLink.hx
src/game/exploration/AdventureInputController.hx
src/game/exploration/DemoWorldBuilder.hx
src/game/exploration/World.hx
src/game/exploration/AdventureMap.hx
src/game/exploration/Pathfinder.hx        (move to src/game/util/, not delete)
src/game/exploration/MapTile.hx           (move to src/game/util/, not delete)
src/game/exploration/MapObject.hx         (move to src/game/util/, not delete)
src/game/exploration/Fog.hx               (delete if not used by BattleVisibility)
src/game/exploration/ResourceKind.hx
src/game/render/AdventureRenderer.hx
src/game/render/MapObjectRenderer.hx
src/game/screen/LevelUpScreen.hx
src/game/screen/TownScreen.hx              (if present)
src/game/screen/TitleMenu.hx
src/game/core/TurnManager.hx
src/game/core/GameState.hx                 (verify; keep if still referenced)
src/game/core/Player.hx                    (verify; keep if still referenced)
src/game/core/Resources.hx                 (verify; keep if still referenced)
src/game/core/Phase.hx                     (verify; keep if still referenced)
src/game/core/TurnController.hx            (verify; keep if still referenced)
src/game/combat/CombatDirector.hx
src/game/SaveLoad.hx                       (delete; rewritten in Phase 5 of AW pivot)
```

**`CombatRequest` adjustment:** drops `attackerHero:Hero` and `defenderHero:Hero` fields (Hero is gone). `BattleScene` field references to `attackerHero`/`defenderHero` are deleted alongside. Hero stat modifiers (`heroAtkMod`/`heroDefMod`) become identity functions or are inlined to `100` until Doctrine-as-Commander work resurrects them in a future branch.

After Phase 0, `haxe build.hxml` must be clean. All three test runners (`test_mission`, `test_tactical`, `test_scene_targeting`) must compile. Pre-existing test failures (`TerrainProfile.mountain` reference, catapult stationary targeting) are not regressions.

## Asset Pipeline

### Source layout

Tiny Swords ships in `Tiny Swords/` at the repo root. Relevant files:

- `Tiny Swords/Terrain/Tileset/Tilemap_color1.png` (576×384, 9×6 tiles) — canonical grass↔cliff 9-slice tileset (palette 1, the green one).
- `Tiny Swords/Terrain/Water/Water.png` (small solid teal) — water-deep base color.
- `Tiny Swords/Terrain/Tileset/Water Foam.png` — water-shore animated frames; we use frame 0 only for now.
- `Tiny Swords/Terrain/Bridge/Bridge_All.png` — bridge components.
- `Tiny Swords/Terrain/Decorations/Bushes/Bushe1-4.png` — forest decoration overlays.

### Pipeline

Copy the source PNGs into `res/sprites/tiny_swords/`. Filenames preserved.

```
res/sprites/tiny_swords/
  tilemap_color1.png
  water.png
  water_foam.png
  bridge_all.png
  bushes/bush1.png
  bushes/bush2.png
  bushes/bush3.png
  bushes/bush4.png
```

The original Tiny Swords folder at the repo root is moved to `Tiny Swords/` → `art_source/Tiny Swords/` to keep source separated from runtime resources. (Rationale: build pipeline only loads from `res/`, but we want the original art preserved for future re-extraction.)

### Atlas JSON

`res/atlases/terrain.json` is replaced wholesale. New structure uses multiple `atlases` entries, each pointing at one of the Tiny Swords PNGs. `AtlasLoader` already supports this (verified — `data.atlases` is iterated as an array).

```jsonc
{
  "atlases": [
    {
      "name": "tiny_terrain_main",
      "image": "sprites/tiny_swords/tilemap_color1.png",
      "sheets": [
        { "name": "main_64", "x": 0, "y": 0,
          "spriteW": 64, "spriteH": 64, "cols": 9, "rows": 6 }
      ]
    },
    {
      "name": "tiny_terrain_water",
      "image": "sprites/tiny_swords/water.png",
      "sheets": [
        { "name": "water_64", "x": 0, "y": 0,
          "spriteW": 64, "spriteH": 64, "cols": 1, "rows": 1 }
      ]
    },
    {
      "name": "tiny_terrain_foam",
      "image": "sprites/tiny_swords/water_foam.png",
      "sheets": [
        { "name": "foam_64", "x": 0, "y": 0,
          "spriteW": 64, "spriteH": 64, "cols": 4, "rows": 1 }
      ]
    },
    {
      "name": "tiny_terrain_bridge",
      "image": "sprites/tiny_swords/bridge_all.png",
      "sheets": [
        { "name": "bridge_64", "x": 0, "y": 0,
          "spriteW": 64, "spriteH": 64, "cols": 3, "rows": 4 }
      ]
    },
    {
      "name": "tiny_terrain_bushes",
      "image": "sprites/tiny_swords/bushes/bush1.png",
      "sheets": [
        { "name": "bush1_64", "x": 0, "y": 0,
          "spriteW": 64, "spriteH": 64, "cols": 1, "rows": 1 }
      ]
    }
    // bush2-4 similarly
  ],
  "sprites": { /* see Sprite Key Catalog below */ }
}
```

The exact sheet dimensions for `tiny_terrain_foam` and `tiny_terrain_bridge` will be verified visually before authoring; the values above are estimates pending sub-grid verification.

## Sprite Key Catalog

The new key set is small and Tiny-Swords-aligned. Names use `TS_` prefix to distinguish them from any legacy keys that might still be referenced during the cleanup window.

### Grass / cliff 9-slice (from `tiny_terrain_main` sheet `main_64`)

The 9×6 grid in Tilemap_color1.png is laid out as:
- Rows 0-2: grass on top of cliff face
- Rows 3-5: cliff plateau / grass elevated, lower transitions
- Specific cell mapping: TBD during implementation by visual inspection.

```jsonc
"sprites": {
  "TS_GRASS_TL":      { "sheet": "main_64", "col": 0, "row": 0 },
  "TS_GRASS_T":       { "sheet": "main_64", "col": 1, "row": 0 },
  "TS_GRASS_TR":      { "sheet": "main_64", "col": 2, "row": 0 },
  "TS_GRASS_L":       { "sheet": "main_64", "col": 0, "row": 1 },
  "TS_GRASS_C":       { "sheet": "main_64", "col": 1, "row": 1 },
  "TS_GRASS_R":       { "sheet": "main_64", "col": 2, "row": 1 },
  "TS_GRASS_BL":      { "sheet": "main_64", "col": 0, "row": 2 },
  "TS_GRASS_B":       { "sheet": "main_64", "col": 1, "row": 2 },
  "TS_GRASS_BR":      { "sheet": "main_64", "col": 2, "row": 2 },

  "TS_CLIFF_TL":      { "sheet": "main_64", "col": 3, "row": 0 },
  "TS_CLIFF_T":       { "sheet": "main_64", "col": 4, "row": 0 },
  "TS_CLIFF_TR":      { "sheet": "main_64", "col": 5, "row": 0 },
  // … and so on; exact rows refined during implementation
}
```

### Water and shore

```jsonc
"TS_WATER_DEEP":     { "sheet": "water_64",  "col": 0, "row": 0 },
"TS_WATER_FOAM":     { "sheet": "foam_64",   "col": 0, "row": 0 }
```

### Bridge

Tiny Swords bridge has horizontal and vertical orientations plus end-caps. We pick a single orientation for Phase 1 (horizontal) and add others if Mission01 needs them.

```jsonc
"TS_BRIDGE_H_LEFT":  { "sheet": "bridge_64", "col": 0, "row": 0 },
"TS_BRIDGE_H_MID":   { "sheet": "bridge_64", "col": 1, "row": 0 },
"TS_BRIDGE_H_RIGHT": { "sheet": "bridge_64", "col": 2, "row": 0 }
```

### Forest decoration (overlay sprites, drawn on top of grass)

```jsonc
"TS_BUSH_1":         { "sheet": "bush1_64", "col": 0, "row": 0 },
"TS_BUSH_2":         { "sheet": "bush2_64", "col": 0, "row": 0 },
"TS_BUSH_3":         { "sheet": "bush3_64", "col": 0, "row": 0 },
"TS_BUSH_4":         { "sheet": "bush4_64", "col": 0, "row": 0 }
```

Total: ~25 keys (versus the legacy 86). The exact count can drift slightly as the 9-slice catalog gets nailed down.

## TerrainSprites Rewrite

`src/game/level/tile/TerrainSprites.hx` is rewritten:

- All legacy methods (`renderMeta`, `renderMetaAt`, `loadMetatiles`, `sandTopLeft`, `rockTopRight`, `stairs`, etc.) are removed.
- New API: a single `renderCell(screen:Screen, cellX:Int, cellY:Int, kind:TerrainKind, neighbors:NeighborMask):Void` that picks the correct 9-slice variant from `kind` and `neighbors`.
- `tileW` / `tileH` constants change from 16 to 64.
- `init(registry:SpriteRegistry):Void` now just resolves the new sprite keys to ids. No metatile composition.

`NeighborMask` is a small bitmask describing which of the 4 cardinal directions matches the same `kind` (used for 9-slice selection).

```haxe
class NeighborMask {
  public static inline var N = 1;
  public static inline var E = 2;
  public static inline var S = 4;
  public static inline var W = 8;
  // 16 combinations → mapped to one of 9 slice positions (TL/T/TR/L/C/R/BL/B/BR).
}
```

The 16→9 reduction table is small enough to inline. Each terrain `kind` (grass, cliff, water-deep, etc.) has its own 9 sprite keys; the bitmask picks among them.

For overlay decorations (bushes), `TerrainSprites` exposes `renderOverlay(screen, cellX, cellY, overlayKind)` separately; overlays don't participate in 9-slice.

## BattleGrid Scale Change

`BattleGrid` currently has compile-time-inline `static inline var W = 24` and `static inline var H = 16`. Cell pixel dimensions are governed by `TerrainSprites.tileW`/`tileH` (currently 16).

This branch:
- Keeps `BattleGrid.W = 24, H = 16` (cell counts unchanged — Phase 1.5 will make them variable).
- `TerrainSprites.tileW` becomes 64. Cell pixel dimensions follow.
- Battle map at 24×16 cells × 64 px = 1536×1024 px. The screen is 1440×864 (from `build.hxml -D windowSize=1440x960` minus chrome) — the map is wider than the viewport. Camera scroll is mandatory, not optional.

## Camera and Scroll

`BattleScene.tickCamera(mouseX, mouseY)` already exists (called by `BootScene.tick`). It implements edge-scrolling. The constants in that method (`SCROLL_SPEED`, `SCROLL_EDGE_PX`) may need re-tuning for 4× larger cells, but the mechanism stays.

`BattleScene.pixelToCell(mx, my)` translates screen pixels to grid cells. With cell size = 64 (vs 16), the divisor changes. The function already takes the current `tileW`/`tileH` from `TerrainSprites`, so updating that constant flows through.

`BattleRenderer.render` is the consumer that draws the map. The render call iterates the grid and calls `TerrainSprites` per cell. The pixel coordinates per cell change automatically once `TerrainSprites.tileW` is 64.

The minimap (currently in `BattleRenderer`) is unaffected — it scales to its own fixed dimension.

## Rollout Phases

### Phase 0 — Strategic-layer cleanup

Delete the §Code Disposition list. Move `Pathfinder` / `MapTile` / `MapObject` to `src/game/util/`. Refactor `CombatRequest` and `BattleScene` to drop `Hero` references. Build clean. Tests pass.

### Phase 1 — Asset relocation

Move `Tiny Swords/` → `art_source/Tiny Swords/`. Copy needed PNGs to `res/sprites/tiny_swords/`. No code changes yet.

### Phase 2 — Atlas rewrite

Replace `res/atlases/terrain.json` with the multi-atlas JSON pointing at Tiny Swords PNGs. Verify via a tiny Haxe script that `AtlasLoader` parses it without error.

### Phase 3 — TerrainSprites rewrite

Rewrite `TerrainSprites` end-to-end with the new API. `tileW`/`tileH` to 64. Delete legacy methods.

### Phase 4 — BattleRenderer update

Update `BattleRenderer.render` (and its peer methods like `hitTestEndTurnButton`, `hitTestActionMenu`) to draw at the new cell size. Re-tune camera scroll constants. Verify the battle scene renders without runtime errors.

### Phase 5 — Visual integration polish

Compose terrain in `BattleScene.seedTerrain` to use the new TerrainKinds. Ensure Mission01's random seed produces a recognizably-Tiny-Swords-looking battlefield. Bushes scattered as forest decorations. Bridge spans the river.

### Phase 6 — Status note + manual playthrough

Document deviations from spec, manual playthrough confirmation, branch ready for merge.

## Testing

- **Existing tests must stay green** (modulo pre-existing failures): `test_mission.hxml`, `test_tactical.hxml`, `test_scene_targeting.hxml`.
- **No new tests required** — this is a rendering retarget; the renderer is integration-tested by manual playthrough only (matches existing pattern).
- **Build verification:** `haxe build.hxml` clean at the end of each phase.
- **Smoke launch:** brief `hl haxecraft.hl` at the end of Phases 4 and 5 to catch missing-sprite or null-deref runtime errors before manual play.

## Open Questions

- **Cliff layout in Tilemap_color1.png** — the exact 9-slice cell coordinates (which row/col is "grass center" vs "cliff top edge", etc.) need visual inspection during Phase 2 implementation. The plan defers this to "look at the PNG, pick coordinates, refine in iteration."
- **Bridge orientation** — Mission01 has a vertical river with a single bridge spot. We need horizontal-bridge tiles. If Tiny Swords' `Bridge_All.png` only has horizontal in clean form, vertical bridges become a deferred problem.
- **Forest as cell-type vs decoration overlay** — Tiny Swords doesn't have a "forest" tile. Mission01 doesn't render forest right now (terrain seeding produces woods via `TerrainProfile.woods()`, but the tile is rendered with `BASE_FULL` + a tint). The new path: forest cells render as grass + a bush overlay sprite. Final cosmetic decision deferred to Phase 5.

## Out of Scope (deferred to follow-ups)

- Unit sprite retargeting (Tiny Swords units in `art_source/Tiny Swords/Units`, separate branch).
- Animated water foam (frames already shipped; trivial to add later).
- Adventure-map / campaign-map rendering (campaign map doesn't exist yet).
- HUD chrome retargeting.
- Mission01 schema overhaul (Phase 1.5 of AW pivot territory).
- Migration of `art_source/` to a different storage strategy (large repo).
