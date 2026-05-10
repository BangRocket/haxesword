# Tiny Swords Battle Tileset Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace battle-scene terrain rendering with the Tiny Swords asset pack at native 64×64 cells, and clear the strategic-layer files queued for deletion as a precondition.

**Architecture:** Strangler-fig continuation. Phase-2 deletions from the AW pivot land first to free `TerrainSprites` for full rewrite. Then the atlas JSON is replaced wholesale to reference Tiny Swords PNGs via multi-atlas, `TerrainSprites` is rewritten with a small 9-slice API at `tileW = 64`, and `BattleRenderer` adjusts to the new cell size.

**Tech Stack:** Haxe 4.x + Heaps. `AtlasLoader` already supports multi-atlas JSON (verified). No new tooling required — Tiny Swords PNGs are referenced directly, not composited.

**Reference spec:** `docs/superpowers/specs/2026-05-10-tiny-swords-tileset.md`.

**Iterative reality:** Tiny Swords' tilemaps are NOT clean 9-slice grids — `Tilemap_color1.png` shows pre-composed arrangements at varying sizes, and some PNGs (water foam, bushes) appear to be sprite sheets at non-64 dimensions. The plan reflects this by including explicit visual-inspection steps and a final iteration phase where coordinates get refined against on-screen rendering.

---

## File Plan

### Deletions (Task 2)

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
src/game/exploration/ResourceKind.hx
src/game/exploration/Fog.hx                   (verify not used by BattleVisibility first)
src/game/render/AdventureRenderer.hx
src/game/render/MapObjectRenderer.hx
src/game/screen/LevelUpScreen.hx
src/game/screen/TitleMenu.hx
src/game/screen/TownScreen.hx                  (if present)
src/game/core/TurnManager.hx
src/game/core/GameState.hx                    (verify deps; keep if BattleScene/CombatDirector still imports)
src/game/core/Player.hx                       (verify deps)
src/game/core/Resources.hx                    (verify deps)
src/game/core/Phase.hx                        (verify deps)
src/game/core/TurnController.hx               (verify deps)
src/game/combat/CombatDirector.hx
src/game/SaveLoad.hx
```

### Moves (Task 2)

```
src/game/exploration/Pathfinder.hx → src/game/util/Pathfinder.hx
src/game/exploration/MapTile.hx    → src/game/util/MapTile.hx
src/game/exploration/MapObject.hx  → src/game/util/MapObject.hx
```

### Modifications

- `src/game/combat/CombatRequest.hx` — drop `attackerHero`/`defenderHero`/`Hero` import. Drop the `terrain` field's import path if it changes (was `game.exploration.MapTile.TerrainType` → moves to `game.util.MapTile.TerrainType`).
- `src/game/combat/BattleScene.hx` — drop `attackerHero`/`defenderHero` fields, drop `attackerMana`/`defenderMana` (heroes carried mana), drop `heroAtkMod`/`heroDefMod` (or stub them to `100`), drop the post-resolve `mana` writeback in `CombatDirector.tick`-equivalent. (Note: `CombatDirector` is being deleted; this writeback is no longer reachable.)
- `src/game/scenes/BootScene.hx` — drop the `mana` writeback if it survived.
- `src/game/level/tile/TerrainSprites.hx` — full rewrite (Task 5).
- `src/game/render/BattleRenderer.hx` — adjust to 64-px cells (Task 6).
- `src/game/level/tile/Tile.hx` and tile subclasses — verify what `TerrainSprites.TILE_GRASS` etc. exposes and prune (Task 5).
- `res/atlases/terrain.json` — replaced wholesale (Task 4).

### New files

- `res/sprites/tiny_swords/` — directory holding copied Tiny Swords PNGs (Task 3).
- `art_source/Tiny Swords/` — relocated source art (Task 3).

---

## Task 1: CombatRequest + BattleScene Hero refactor

**Goal:** drop hero references from the combat module so deleting `Hero.hx` in Task 2 doesn't break compilation.

**Files:**
- Modify: `src/game/combat/CombatRequest.hx`
- Modify: `src/game/combat/BattleScene.hx`
- Modify: `src/game/scenes/BootScene.hx` (if it touches hero/mana fields)

- [ ] **Step 1: Read the current shape**

```bash
grep -n "attackerHero\|defenderHero\|attackerMana\|defenderMana\|heroAtkMod\|heroDefMod" src/game/combat/CombatRequest.hx src/game/combat/BattleScene.hx
```

Note every line that references these fields. They all need to go or be inlined to constants.

- [ ] **Step 2: Rewrite `CombatRequest.hx`**

Drop `attackerHero`, `defenderHero`, the `Hero` import, and the constructor params for them.

```haxe
package game.combat;

import game.combat.Army;
import game.exploration.MapTile.TerrainType;

class CombatRequest {
	public var attacker:Army;
	public var defender:Army;
	public var terrain:TerrainType;
	public var canFlee:Bool;
	public var canSurrender:Bool;
	public var fogOfWar:Bool;

	public function new(attacker:Army, defender:Army, terrain:TerrainType,
	                    canFlee:Bool = false, canSurrender:Bool = false,
	                    fogOfWar:Bool = false) {
		this.attacker = attacker;
		this.defender = defender;
		this.terrain = terrain;
		this.canFlee = canFlee;
		this.canSurrender = canSurrender;
		this.fogOfWar = fogOfWar;
	}
}
```

> **Note:** the import path `game.exploration.MapTile.TerrainType` will become `game.util.MapTile.TerrainType` after Task 2 moves the file. Update this import in Task 2's edits, not now.

- [ ] **Step 3: Rewrite `BattleScene.hx` to drop hero fields**

In the existing `BattleScene.hx`:

a. Remove these public fields: `attackerHero:Hero`, `defenderHero:Hero`, `attackerMana:Int`, `defenderMana:Int`, `attackerCastThisRound:Bool`, `defenderCastThisRound:Bool`. (Or whichever subset exists — verify with grep.)

b. In the constructor, remove the lines that read `req.attackerHero` / `req.defenderHero` and that initialize `attackerMana`/`defenderMana`.

c. Replace `heroAtkMod` and `heroDefMod` with stub returns:

```haxe
public function heroAtkMod(side:Side, unitType:TacticalUnitType):Int {
	return 100;
}
public function heroDefMod(side:Side, unitType:TacticalUnitType):Int {
	return 100;
}
```

(The methods stay because `TacticalDamageModel` calls them. They become identity multipliers — Doctrine-as-Commander work in a future branch resurrects real bonuses.)

d. Remove the `import game.exploration.Hero;` line.

- [ ] **Step 4: Update `BootScene.hx` (drop the CombatRequest call's hero/option params)**

Find the line constructing the `CombatRequest` in `BootScene.hx`:

```haxe
var request = new CombatRequest(
	new Army(attackerStacks),
	new Army(defenderStacks),
	state.legacyTerrain,
	null, null,           // ← drop these (heroes)
	false, false, false   // ← drop the trailing two if signature collapsed
);
```

The new constructor takes 6 params instead of 8. Update accordingly:

```haxe
var request = new CombatRequest(
	new Army(attackerStacks),
	new Army(defenderStacks),
	state.legacyTerrain,
	false, false, false  // canFlee, canSurrender, fogOfWar
);
```

Also update `MissionAdapter.hx` which constructs `CombatRequest` similarly. Adjust the `null, null,` removal.

- [ ] **Step 5: Verify build**

`haxe build.hxml`. Expect errors from files that still import `Hero` or reference `attackerHero` — these will be deleted in Task 2 anyway, but Task 1 must compile clean ON ITS OWN. Add `#if false` guards around the body of:

- `src/game/combat/CombatDirector.hx` (entire file body, since it heavily uses Hero/world)

This guard is temporary — Task 2 deletes the file outright.

- [ ] **Step 6: Run tests**

```bash
haxe test_mission.hxml && hl /tmp/haxecraft_mission_test.hl
```

All 17 assertions must pass.

- [ ] **Step 7: Commit**

```bash
git add src/game/combat/CombatRequest.hx src/game/combat/BattleScene.hx \
        src/game/scenes/BootScene.hx src/game/campaign/MissionAdapter.hx \
        src/game/combat/CombatDirector.hx
git commit -m "refactor(combat): drop Hero references from CombatRequest/BattleScene"
```

---

## Task 2: Strategic-layer deletions + util/ moves

**Goal:** Delete the queued AW-pivot Phase-2 dead-weight files and relocate utility primitives. After this task, the `src/game/exploration/` directory is empty (or nearly so) and `src/game/util/` exists.

- [ ] **Step 1: Verify `Fog.hx` usage before deletion**

```bash
grep -rn "import game.exploration.Fog\|new Fog\b" src/ --include="*.hx"
```

If anything outside `exploration/` references `Fog`, it cannot be deleted in this task. If grep returns only `exploration/` files (which are also being deleted), proceed with deletion.

- [ ] **Step 2: Verify `core/` files dependencies**

```bash
grep -rn "import game.core" src/ --include="*.hx" | grep -v "^src/game/core/" | grep -v "^src/game/exploration/"
```

This shows what outside `core/` and `exploration/` still imports `core/` files. If `BattleScene` or other surviving combat code imports `Phase`, `TurnController`, `GameState`, `Player`, or `Resources`, those `core/` files must be KEPT (only delete the ones with no surviving consumers). Most likely:
- `TurnManager.hx` → DELETE (only used by old Game.hx).
- `GameState.hx`, `Player.hx`, `Resources.hx`, `Phase.hx`, `TurnController.hx` → likely DELETE if `BattleScene` doesn't import them. Verify with grep.

Update the deletion list based on grep findings before running Step 3.

- [ ] **Step 3: Delete the dead-weight files**

```bash
git rm src/game/exploration/Hero.hx \
       src/game/exploration/HeroMovementController.hx \
       src/game/exploration/Town.hx \
       src/game/exploration/Mine.hx \
       src/game/exploration/WanderingStack.hx \
       src/game/exploration/StrategyAI.hx \
       src/game/exploration/ResourcePile.hx \
       src/game/exploration/Faction.hx \
       src/game/exploration/DwellingState.hx \
       src/game/exploration/StairLink.hx \
       src/game/exploration/AdventureInputController.hx \
       src/game/exploration/DemoWorldBuilder.hx \
       src/game/exploration/World.hx \
       src/game/exploration/AdventureMap.hx \
       src/game/exploration/ResourceKind.hx \
       src/game/render/AdventureRenderer.hx \
       src/game/render/MapObjectRenderer.hx \
       src/game/screen/LevelUpScreen.hx \
       src/game/screen/TitleMenu.hx \
       src/game/core/TurnManager.hx \
       src/game/combat/CombatDirector.hx \
       src/game/SaveLoad.hx
```

If any path doesn't exist (e.g. `TownScreen.hx`), `git rm` will error — drop it from the list.

Add the `core/` files (`GameState`, `Player`, etc.) IF Step 2 confirmed nothing surviving uses them. Otherwise leave them alone.

Add `Fog.hx` IF Step 1 confirmed no surviving consumers.

- [ ] **Step 4: Move utility primitives**

```bash
mkdir -p src/game/util
git mv src/game/exploration/Pathfinder.hx src/game/util/Pathfinder.hx
git mv src/game/exploration/MapTile.hx    src/game/util/MapTile.hx
git mv src/game/exploration/MapObject.hx  src/game/util/MapObject.hx
```

- [ ] **Step 5: Update package declarations and imports**

In each moved file, change `package game.exploration;` to `package game.util;`.

Then update every importer:

```bash
grep -rln "game.exploration.Pathfinder\|game.exploration.MapTile\|game.exploration.MapObject" src/ test/ --include="*.hx"
```

For each file in the output, replace `game.exploration.` with `game.util.` for those three types (use a sed/find-replace, or hand-edit; the count should be small after the deletions in Step 3 since most consumers were dead-weight files now gone).

Likely importers after deletions:
- `src/game/combat/CombatRequest.hx` (`MapTile.TerrainType`)
- `src/game/combat/BattleScene.hx` (`MapTile.TerrainType`)
- `src/game/combat/Side.hx` (maybe)
- `src/game/campaign/MissionState.hx`
- `src/game/campaign/MissionDef.hx`
- `test/MissionDefTest.hx`
- `src/game/util/MapTile.hx` itself (if it imports MapObject)
- `src/game/util/MapObject.hx` (if it imports MapTile)

- [ ] **Step 6: Verify build clean**

`haxe build.hxml`. Errors mean Step 2's grep missed a dependency — track down the import and either resolve (move the importer's reference) or pull a `core/` file back from the deletion list.

- [ ] **Step 7: Run all test runners**

```bash
haxe test_mission.hxml && hl /tmp/haxecraft_mission_test.hl
haxe test_tactical.hxml
haxe test_scene_targeting.hxml && hl /tmp/haxecraft_scene_targeting_test.hl
```

`test_mission` MUST be all-pass. `test_tactical` and `test_scene_targeting` may stay at their pre-existing failures from before this branch — verify the failure modes haven't changed.

- [ ] **Step 8: Commit**

```bash
git add src/game/util/ src/game/combat/ src/game/campaign/ test/
git commit -m "refactor: delete strategic-layer dead-weight; move primitives to util/"
```

---

## Task 3: Asset relocation

**Goal:** Get Tiny Swords PNGs into `res/sprites/tiny_swords/` (where `hxd.Res` can load them) and move the original art to `art_source/`.

**Files:**
- Move: `Tiny Swords/` → `art_source/Tiny Swords/`
- Create: `res/sprites/tiny_swords/` (with copied PNGs)

- [ ] **Step 1: Move source art**

```bash
mkdir -p art_source
git mv "Tiny Swords" "art_source/Tiny Swords"
```

(The `Tiny Swords/` dir is currently untracked. `git mv` requires it to be tracked — if it errors, use `mv` and `git add` the new path.)

If the dir is untracked:

```bash
mkdir -p art_source
mv "Tiny Swords" "art_source/Tiny Swords"
```

No `git add` needed since the original was untracked. The new location is also outside `res/` so it stays untracked too (intentional — we don't ship raw art in the build).

- [ ] **Step 2: Create runtime resource directory**

```bash
mkdir -p res/sprites/tiny_swords/bushes
```

- [ ] **Step 3: Copy needed PNGs into res/**

```bash
cp "art_source/Tiny Swords/Terrain/Tileset/Tilemap_color1.png" res/sprites/tiny_swords/tilemap_color1.png
cp "art_source/Tiny Swords/Terrain/Water/Water.png"             res/sprites/tiny_swords/water.png
cp "art_source/Tiny Swords/Terrain/Tileset/Water Foam.png"      res/sprites/tiny_swords/water_foam.png
cp "art_source/Tiny Swords/Terrain/Bridge/Bridge_All.png"       res/sprites/tiny_swords/bridge_all.png
cp "art_source/Tiny Swords/Terrain/Decorations/Bushes/Bushe1.png" res/sprites/tiny_swords/bushes/bush1.png
cp "art_source/Tiny Swords/Terrain/Decorations/Bushes/Bushe2.png" res/sprites/tiny_swords/bushes/bush2.png
cp "art_source/Tiny Swords/Terrain/Decorations/Bushes/Bushe3.png" res/sprites/tiny_swords/bushes/bush3.png
cp "art_source/Tiny Swords/Terrain/Decorations/Bushes/Bushe4.png" res/sprites/tiny_swords/bushes/bush4.png
```

- [ ] **Step 4: Verify dimensions**

```bash
file res/sprites/tiny_swords/*.png res/sprites/tiny_swords/bushes/*.png
```

Record the actual dimensions of each PNG. The atlas JSON in Task 4 needs accurate cols/rows. Expected:
- `tilemap_color1.png`: 576×384 → 9×6 at 64px
- `water.png`: small (probably 64×64 or smaller)
- `water_foam.png`: 3072×192 → likely 16 frames × 1 row at 192×192 (OR 48×3 at 64px — verify visually)
- `bridge_all.png`: dimensions TBD — verify
- `bushes/bush*.png`: dimensions TBD — verify

If `water_foam` turns out to be 192-px frames not 64-px, drop foam from the atlas for now (animation is deferred per spec).

- [ ] **Step 5: Commit**

```bash
git add res/sprites/tiny_swords/
git commit -m "assets(tiny-swords): import battle terrain art into res/sprites/tiny_swords"
```

(`art_source/` stays untracked — large raw art doesn't belong in a runtime-resources commit.)

---

## Task 4: Atlas JSON rewrite

**Goal:** Replace `res/atlases/terrain.json` with a new multi-atlas JSON pointing at the Tiny Swords PNGs.

**Files:**
- Replace: `res/atlases/terrain.json`

**This task requires visual inspection of `res/sprites/tiny_swords/tilemap_color1.png` to identify cell coordinates for the 9-slice grass and cliff pieces.**

- [ ] **Step 1: Visually inspect `tilemap_color1.png`**

Open the file (the `Read` tool can display PNGs). Identify which 64×64 cells are:

- Pure grass center (no edges, no decorations) — the "fill" tile.
- Grass top edge (grass below, transparent above).
- Grass bottom edge.
- Grass left edge.
- Grass right edge.
- Grass corners (TL, TR, BL, BR).
- Cliff top (rock face, top-most row visible).
- Cliff middle (rock body).
- Cliff bottom (rock face bottom).

The image is 576×384 = 9 cols × 6 rows. Sometimes a "cell" in Tiny Swords' layout is bordered by transparent space — the actual grass tile uses a 64×64 region with grass in the middle and transparent edges. Sometimes the grass occupies multiple adjacent cells. Pick the cells that are USEFUL as standalone fillable tiles, not the empty borders.

Record your picks as `(col, row)` pairs.

- [ ] **Step 2: Inspect water/bridge/bush PNGs**

Read each PNG. Pick a single coordinate per terrain element:

- `water.png`: if the image is 64×64, that's the only tile (col 0, row 0).
- `bridge_all.png`: identify which 64×64 cells are usable bridge segments. We need at least one horizontal-bridge tile.
- `bush1.png` (and bush2-4 if you want variety): each is likely one or several frames; pick frame 0.

Record findings.

- [ ] **Step 3: Write new `terrain.json`**

Replace the entire contents of `res/atlases/terrain.json` with this template. Fill in `col`/`row` values from Steps 1-2:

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
      "name": "tiny_terrain_bridge",
      "image": "sprites/tiny_swords/bridge_all.png",
      "sheets": [
        { "name": "bridge_64", "x": 0, "y": 0,
          "spriteW": 64, "spriteH": 64, "cols": <FILL>, "rows": <FILL> }
      ]
    },
    {
      "name": "tiny_terrain_bush",
      "image": "sprites/tiny_swords/bushes/bush1.png",
      "sheets": [
        { "name": "bush_64", "x": 0, "y": 0,
          "spriteW": 64, "spriteH": 64, "cols": <FILL>, "rows": 1 }
      ]
    }
  ],
  "sprites": {
    "TS_GRASS_C":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_T":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_B":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_L":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_R":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_TL":     { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_TR":     { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_BL":     { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_GRASS_BR":     { "sheet": "main_64", "col": <FILL>, "row": <FILL> },

    "TS_CLIFF_T":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_CLIFF_M":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },
    "TS_CLIFF_B":      { "sheet": "main_64", "col": <FILL>, "row": <FILL> },

    "TS_WATER_DEEP":   { "sheet": "water_64",  "col": 0, "row": 0 },

    "TS_BRIDGE_H":     { "sheet": "bridge_64", "col": <FILL>, "row": <FILL> },

    "TS_BUSH":         { "sheet": "bush_64",   "col": 0, "row": 0 }
  }
}
```

If `water_foam.png` is 192-px frames (not 64), DO NOT add a foam atlas — the spec defers animation. Foam stays out of this branch.

- [ ] **Step 4: Verify atlas parses without error**

The atlas is loaded by `Game.init()`. Try a partial build verification:

```bash
haxe build.hxml
```

The atlas isn't validated at compile-time — it's a runtime load. So the build will pass even if coordinates are wrong; the test is whether `hl haxecraft.hl` boots without throwing. **DO NOT launch the game yet** — `TerrainSprites` is still the legacy version expecting old keys. This step is purely "JSON syntax is valid."

`python3 -c "import json; json.load(open('res/atlases/terrain.json'))"` (or equivalent) confirms JSON validity.

- [ ] **Step 5: Commit**

```bash
git add res/atlases/terrain.json
git commit -m "assets: replace terrain atlas with Tiny Swords multi-atlas references"
```

---

## Task 5: TerrainSprites rewrite

**Goal:** Replace `src/game/level/tile/TerrainSprites.hx` with the new 64-px API. The legacy methods (`renderMeta`, `renderMetaAt`, `loadMetatiles`, `sandTopLeft`, etc.) are deleted.

**Files:**
- Replace: `src/game/level/tile/TerrainSprites.hx`
- Modify (likely delete or simplify): tile subclasses in `src/game/level/tile/` (`SandTile.hx`, `RockTile.hx`, `GrassTile.hx`, `DirtTile.hx`, `StairsTile.hx`, `Tile.hx`, `TerrainMetaTile.hx`)

- [ ] **Step 1: Read existing `TerrainSprites.hx` and tile subclasses**

```bash
ls src/game/level/tile/
wc -l src/game/level/tile/*.hx
```

Understand which tile classes existed and what the renderer called. Most can probably be deleted alongside `TerrainSprites`'s old methods.

- [ ] **Step 2: Survey what `BattleRenderer` needs from `TerrainSprites`**

```bash
grep -n "TerrainSprites\." src/game/render/BattleRenderer.hx
```

Likely:
- `TerrainSprites.tileW`, `TerrainSprites.tileH` (constants)
- `TerrainSprites.renderMeta(...)` for the legacy COMBAT_TREE etc.
- `TerrainSprites.renderCell(...)` (or similar)

Note these. They define the new API surface.

- [ ] **Step 3: Define `TerrainKind` enum**

The new TerrainSprites uses an enum to dispatch to terrain-specific 9-slice keys. Add (if not already present):

```haxe
package game.level.tile;

enum TerrainKind {
	Grass;
	Cliff;
	WaterDeep;
	Bridge;
	Bush;  // overlay-only, not 9-sliced
}
```

Save as `src/game/level/tile/TerrainKind.hx`.

(Note: there's already a `game.campaign.TerrainKind` — that's the mission-data enum. Keep them separate; the campaign one describes authored mission terrain (`Plain`, `Forest`, `Mountain`, etc.), the level-tile one describes rendering (`Grass`, `Cliff`, etc.). A small mapping function bridges them.)

- [ ] **Step 4: Write new `TerrainSprites.hx`**

```haxe
package game.level.tile;

import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.gfx.SpriteRegistry;

/**
 * Tiny Swords battle terrain renderer. 64x64 px cells.
 *
 * 9-slice variant selection is driven by a 4-bit cardinal-neighbor mask:
 * bit 0 = north neighbor same kind, bit 1 = east, bit 2 = south, bit 3 = west.
 * Each kind has its own 9 sprite ids (TL/T/TR/L/C/R/BL/B/BR) keyed by which
 * edges face a different kind.
 */
class TerrainSprites {
	public static inline var tileW:Int = 64;
	public static inline var tileH:Int = 64;

	// Resolved sprite ids per kind. The 9 slots are TL/T/TR/L/C/R/BL/B/BR.
	static var grass:Array<SpriteId>;
	static var cliff:Array<SpriteId>;
	static var waterDeep:SpriteId;
	static var bridge:SpriteId;
	static var bush:SpriteId;

	public static function init(registry:SpriteRegistry):Void {
		grass = [
			registry.get("TS_GRASS_TL"), registry.get("TS_GRASS_T"),  registry.get("TS_GRASS_TR"),
			registry.get("TS_GRASS_L"),  registry.get("TS_GRASS_C"),  registry.get("TS_GRASS_R"),
			registry.get("TS_GRASS_BL"), registry.get("TS_GRASS_B"),  registry.get("TS_GRASS_BR"),
		];
		cliff = [
			SpriteId.NONE,                 registry.get("TS_CLIFF_T"), SpriteId.NONE,
			SpriteId.NONE,                 registry.get("TS_CLIFF_M"), SpriteId.NONE,
			SpriteId.NONE,                 registry.get("TS_CLIFF_B"), SpriteId.NONE,
		];
		waterDeep = registry.get("TS_WATER_DEEP");
		bridge    = registry.get("TS_BRIDGE_H");
		bush      = registry.get("TS_BUSH");
	}

	public static function renderCell(screen:Screen, cellX:Int, cellY:Int,
	                                  kind:TerrainKind, neighborMask:Int):Void {
		var pxX = cellX * tileW;
		var pxY = cellY * tileH;
		switch (kind) {
			case Grass:
				var slot = sliceSlot(neighborMask);
				screen.drawSprite(pxX, pxY, grass[slot]);
			case Cliff:
				// Cliff is a vertical strip — only top/middle/bottom variants matter.
				// Use the bit pattern: if there's a same-kind cliff above, render middle/bottom; else top.
				var hasNorth = (neighborMask & 1) != 0;
				var hasSouth = (neighborMask & 4) != 0;
				var slot = if (!hasNorth) 1                  // top edge
				           else if (!hasSouth) 7             // bottom edge
				           else 4;                             // middle
				screen.drawSprite(pxX, pxY, cliff[slot]);
			case WaterDeep:
				screen.drawSprite(pxX, pxY, waterDeep);
			case Bridge:
				screen.drawSprite(pxX, pxY, bridge);
			case Bush:
				screen.drawSprite(pxX, pxY, bush);
		}
	}

	// 16-combination → 9-slot selection. bit 0 = N, 1 = E, 2 = S, 3 = W.
	// "1" means "neighbor matches"; "0" means "neighbor is a different kind".
	// For the corner/edge selection, pick the slot that corresponds to which
	// faces have different kinds. Example: neighborMask & N=0 means top face is
	// an edge. If only top is an edge → T (slot 1). If top AND left are edges →
	// TL (slot 0). Etc.
	static inline function sliceSlot(mask:Int):Int {
		var n = (mask & 1) == 0;   // north is different
		var e = (mask & 2) == 0;   // east is different
		var s = (mask & 4) == 0;   // south is different
		var w = (mask & 8) == 0;   // west is different
		// Corners (two adjacent edges different).
		if (n && w) return 0;       // TL
		if (n && e) return 2;       // TR
		if (s && w) return 6;       // BL
		if (s && e) return 8;       // BR
		// Edges (one edge different).
		if (n) return 1;            // T
		if (s) return 7;            // B
		if (w) return 3;            // L
		if (e) return 5;            // R
		// All neighbors match → center fill.
		return 4;
	}
}
```

Notes for the implementer:

- The `screen.drawSprite(pxX, pxY, spriteId)` call may not be the actual API — verify `engine.gfx.Screen` for the right method (likely `drawSprite`, `render`, or `blit`). Check with `grep -n "drawSprite\|public function render\|blit" src/engine/gfx/Screen.hx`.
- `SpriteId.NONE` may not exist on the `SpriteId` abstract — check `src/engine/gfx/SpriteId.hx`. If not present, leave `cliff[0]` etc. uninitialized (the code never reaches those slots) or use the same id as the "valid" slot.
- The cliff-rendering branch is heuristic. Refine in Task 8 (visual iteration).

- [ ] **Step 5: Delete legacy tile subclasses**

```bash
git rm src/game/level/tile/Tile.hx \
       src/game/level/tile/TerrainMetaTile.hx \
       src/game/level/tile/SandTile.hx \
       src/game/level/tile/RockTile.hx \
       src/game/level/tile/GrassTile.hx \
       src/game/level/tile/DirtTile.hx \
       src/game/level/tile/StairsTile.hx
```

Drop any path that doesn't exist locally.

**`Game.hx` updates required:** the slim Game.hx (from MVP A) currently has these three lines that depend on the deleted classes:

```haxe
Tile.init();
TerrainSprites.init(spriteRegistry);
Tile.grass.spriteId = TerrainSprites.TILE_GRASS;
```

After this task:
- Delete the `Tile.init();` line entirely.
- Delete the `Tile.grass.spriteId = TerrainSprites.TILE_GRASS;` line entirely (Tile is gone, and the new TerrainSprites doesn't export `TILE_GRASS` anyway).
- Keep `TerrainSprites.init(spriteRegistry);` — the new TerrainSprites still has an `init` method that resolves the new TS_* sprite keys.
- Drop the `import engine.level.tile.Tile;` line.

- [ ] **Step 6: Verify build**

`haxe build.hxml`. Expect errors from `BattleRenderer.hx` (still calls old `TerrainSprites.renderMeta`/`renderCell` with old keys) — these are fixed in Task 6.

If errors mention OTHER files (anything outside `BattleRenderer`), the deletions in Steps 5 left a broken consumer. Track it down.

`haxe test_mission.hxml` should still build clean if MissionDef chain doesn't depend on tile subclasses.

- [ ] **Step 7: Commit (build still red on BattleRenderer — that's expected)**

Use `--allow-empty` only if absolutely needed; otherwise the diff should compile-fail in BattleRenderer but be a coherent intermediate state.

```bash
git add src/game/level/tile/ src/game/Game.hx
git commit -m "refactor(terrain): rewrite TerrainSprites for 64px Tiny Swords cells"
```

If the build truly cannot proceed, surface as BLOCKED and the controller will resolve before Task 6.

---

## Task 6: BattleRenderer adjustment for 64px cells

**Goal:** Update `BattleRenderer` to use the new `TerrainSprites.renderCell` API with the new 64-px cell size, and re-tune any pixel constants. Restore build clean.

**Files:**
- Modify: `src/game/render/BattleRenderer.hx`
- Modify: `src/game/combat/BattleScene.hx` (for any cell-size constants it owns)

- [ ] **Step 1: Survey `BattleRenderer.hx`**

```bash
wc -l src/game/render/BattleRenderer.hx
grep -n "tileW\|tileH\|TerrainSprites\.\|16\|*64" src/game/render/BattleRenderer.hx | head -40
```

Identify every place that:
- Calls `TerrainSprites.renderMeta(...)` or similar legacy method.
- Uses a hardcoded tile size (search for literal `16`, `* 16`, etc.).
- Computes pixel positions from cell coordinates.

- [ ] **Step 2: Replace terrain rendering loop**

Find the section that renders the terrain grid (likely a nested for-loop over `BattleGrid.W`/`BattleGrid.H`). Replace it with a call to `TerrainSprites.renderCell(screen, cellX, cellY, kind, neighborMask)`.

The `kind` comes from inspecting `grid.terrain[i]` — which is currently a `TerrainProfile`. You need a small `TerrainProfile → TerrainKind` mapping:

```haxe
// In BattleRenderer or a util:
static function profileToKind(profile:TerrainProfile):TerrainKind {
	// Match TerrainProfile factory names approximately.
	if (profile == TerrainProfile.river()) return WaterDeep;
	if (profile == TerrainProfile.bridge()) return Bridge;
	if (profile == TerrainProfile.woods()) return Bush;       // bush overlay over grass
	if (profile == TerrainProfile.water()) return WaterDeep;
	// road, plain, rough, shoal, dirt → grass for now
	return Grass;
}
```

(`TerrainProfile` factories return new instances, so equality may not work — verify whether `TerrainProfile` defines `equals` or has identity. If they're factory instances re-used as singletons, `==` may work; else compare a tag field.)

The `neighborMask` is computed by reading the 4 cardinal neighbors and checking if they share the same kind:

```haxe
function neighborMaskAt(cellX:Int, cellY:Int, kind:TerrainKind):Int {
	var mask = 0;
	if (sameKindAt(cellX, cellY - 1, kind)) mask |= 1;  // N
	if (sameKindAt(cellX + 1, cellY, kind)) mask |= 2;  // E
	if (sameKindAt(cellX, cellY + 1, kind)) mask |= 4;  // S
	if (sameKindAt(cellX - 1, cellY, kind)) mask |= 8;  // W
	return mask;
}

function sameKindAt(cx:Int, cy:Int, kind:TerrainKind):Bool {
	if (cx < 0 || cy < 0 || cx >= BattleGrid.W || cy >= BattleGrid.H) {
		// Off-map neighbors count as "same" for edge cells, so the perimeter
		// gets center-fill rather than edges. (Adjust based on visual feedback.)
		return true;
	}
	return profileToKind(grid.terrain[cy * BattleGrid.W + cx]) == kind;
}
```

- [ ] **Step 3: Update unit rendering position math**

Anywhere unit screen coords are computed (e.g., `unit.x * 16` for the old cell size), change to `unit.x * TerrainSprites.tileW`. Use the constant, not a literal.

- [ ] **Step 4: Update overlay rendering (move/attack range)**

Cell overlay uses pixel coords too. Multiply by `TerrainSprites.tileW`/`tileH` not by 16.

- [ ] **Step 5: Re-tune scroll edge constant in BattleScene**

`SCROLL_EDGE_PX` is currently 12 for 16-px cells. At 64-px cells, edge-scroll should kick in at maybe 32-48 px. Pick 32.

```haxe
public static inline var SCROLL_EDGE_PX = 32;  // was 12
```

`SCROLL_SPEED` may also want bumping for the larger map; try 8 (was 4).

- [ ] **Step 6: Build clean**

`haxe build.hxml` — should now compile.

If errors persist, identify whether they're in `BattleRenderer`, `BattleScene`, or somewhere else, and resolve.

- [ ] **Step 7: Smoke launch (no manual play)**

```bash
hl haxecraft.hl > /tmp/smoke.out 2> /tmp/smoke.err &
GAME_PID=$!
sleep 3
kill $GAME_PID 2>/dev/null
wait $GAME_PID 2>/dev/null
cat /tmp/smoke.err
```

`smoke.err` should be empty. If it shows any "Unknown sprite", "null", or trace-back, fix before proceeding. Common errors:

- `Unknown sprite: TS_GRASS_C` → atlas didn't load or the key isn't defined; verify `terrain.json` parsed and the registry has the key.
- Null pointer in `renderCell` → `TerrainSprites.init()` wasn't called or sprite ids are NONE.

- [ ] **Step 8: Commit**

```bash
git add src/game/render/BattleRenderer.hx src/game/combat/BattleScene.hx
git commit -m "refactor(render): BattleRenderer at 64px cells using new TerrainSprites"
```

---

## Task 7: BattleScene.seedTerrain rework for new TerrainKinds

**Goal:** `BattleScene.seedTerrain` currently scatters `TerrainProfile.woods()` and `TerrainProfile.river()` features randomly. After Task 6, those still render but the visual variety is poor. This task tweaks the seeding logic to produce visually coherent Tiny Swords battlefields.

**Files:**
- Modify: `src/game/combat/BattleScene.hx`

- [ ] **Step 1: Read current `seedTerrain`**

`sed -n '110,180p' src/game/combat/BattleScene.hx`

Note the feature scatter logic (woods, rough, river, bridge).

- [ ] **Step 2: Adjust feature distribution**

Current logic places ~5 woods clumps, ~2 rough patches, plus a vertical or horizontal river with a single bridge. For Tiny Swords:

- Reduce woods to ~3 clumps (bushes are decorations, not full cells — too many is messy).
- Drop "rough" entirely (no Tiny Swords analog at this stage; falls back to grass).
- Keep river + bridge logic; the renderer now draws TS_WATER_DEEP and TS_BRIDGE_H respectively.

Concretely, modify the `features` array in `seedTerrain`:

```haxe
var features:Array<{profile:TerrainProfile, count:Int, clump:Int}> = [
	{profile: TerrainProfile.woods(), count: 3, clump: 2},
	// rough dropped; falls back to plain grass
];
```

- [ ] **Step 3: Smoke launch + visual check**

```bash
haxe build.hxml
hl haxecraft.hl > /tmp/smoke2.out 2> /tmp/smoke2.err &
GAME_PID=$!
sleep 3
kill $GAME_PID 2>/dev/null
cat /tmp/smoke2.err
```

If error-free, the visual is good enough for the iteration phase (Task 8).

- [ ] **Step 4: Commit**

```bash
git add src/game/combat/BattleScene.hx
git commit -m "refactor(combat): seed terrain with fewer features for Tiny Swords visuals"
```

---

## Task 8: Visual iteration

**Goal:** Confirm rendering looks right; fix coordinate picks in `terrain.json` if any cells are wrong; tune cliff rendering, bush placement, scroll feel.

**Files:** likely `res/atlases/terrain.json`, possibly `src/game/level/tile/TerrainSprites.hx`, possibly `src/game/render/BattleRenderer.hx`.

This task is inherently interactive — the controller (or the user) launches the game, observes, identifies what's visually wrong, and adjusts. Subagents can't drive this loop; the implementer SHOULD report DONE_WITH_CONCERNS after Task 7 and let the controller take over.

- [ ] **Step 1: Manual launch**

```bash
hl haxecraft.hl
```

Move around the battlefield. Observe:
- Grass center fills look correct (no edge artifacts).
- Grass edges meet other terrain types cleanly.
- Cliffs render as expected (not used in random seeding right now, so may not appear).
- Bushes (woods cells) render as overlays.
- Bridge spans the river.
- Camera scroll feels right at 64-px cells.

- [ ] **Step 2: Fix wrong coordinates**

If any sprite key in `terrain.json` points at the wrong cell (e.g., what should be "TS_GRASS_C" actually shows a corner), adjust the col/row in the JSON and reload.

- [ ] **Step 3: Tune SCROLL_EDGE_PX, SCROLL_SPEED**

If scroll feels too aggressive or too slow at 64-px cells, adjust.

- [ ] **Step 4: Commit any fixes**

```bash
git add res/atlases/terrain.json [other modified files]
git commit -m "fix(terrain): coordinate corrections from visual iteration"
```

May be multiple small commits.

---

## Task 9: Status note

**Files:**
- Create: `docs/superpowers/notes/2026-05-10-tiny-swords-status.md`

- [ ] **Step 1: Final build + test verification**

```bash
haxe build.hxml \
  && haxe test_mission.hxml \
  && hl /tmp/haxecraft_mission_test.hl
```

Both must succeed. Existing `test_tactical` and `test_scene_targeting` may stay at their pre-existing failure modes — no regressions introduced.

- [ ] **Step 2: Write status note**

Cover:
- What works (boot path, render at 64px, Tiny Swords art visible).
- Any deferred items (animation, unit retarget, extra terrain types).
- Branch state and merge readiness.

Template:

```markdown
# Tiny Swords Tileset Status — 2026-05-10

Battle terrain is now rendered with Tiny Swords assets at native 64×64 px.
The strategic-layer dead-weight queued for AW pivot Phase 2 was deleted as
a precondition.

## What works
- Slim Game.hx → BootScene → BattleScene at 64px cells.
- Grass / cliff / water / bridge / bush rendering.
- Camera scrolls smoothly at the new scale.
- All campaign tests pass (17/17 assertions).

## Deferred / out-of-scope
- Unit sprite retargeting (next branch).
- Animated water foam.
- Adventure / campaign map rendering.
- HUD chrome resizing.

## Branch state
Branch `tiny-swords-tileset` is N commits ahead of `aw-pivot-mvp-a`.
Ready for review and merge into `aw-pivot-mvp-a`, or directly into `master`
if `aw-pivot-mvp-a` is rolled in alongside.
```

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/notes/2026-05-10-tiny-swords-status.md
git commit -m "docs: Tiny Swords tileset status — battle terrain retarget complete"
```

---

## Summary

| Task | Effort | What |
|---|---|---|
| 1 | medium | CombatRequest + BattleScene Hero refactor (preconditions for Task 2). |
| 2 | medium | Delete strategic-layer files; move Pathfinder/MapTile/MapObject to util/. |
| 3 | small | Asset relocation: Tiny Swords → art_source/, copy needed PNGs to res/. |
| 4 | medium | Atlas JSON rewrite (visual inspection required). |
| 5 | medium | TerrainSprites rewrite at 64px with 9-slice API. |
| 6 | medium | BattleRenderer adjustment for new cell size + new TerrainSprites API. |
| 7 | small | Tweak BattleScene.seedTerrain feature distribution. |
| 8 | iterative | Visual iteration: launch, fix wrong coords, tune scroll. |
| 9 | small | Status note + final verification. |

**Exit criterion:** `hl haxecraft.hl` boots into a battle on a recognizably-Tiny-Swords-looking 64-px tilemap. All campaign tests still pass. Branch ready for merge.
