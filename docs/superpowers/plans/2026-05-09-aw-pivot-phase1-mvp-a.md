# AW Pivot Phase 1 (MVP A — slim) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Launch the app and land directly in `Mission01` (a battle authored as a `MissionDef` and run through the existing `BattleScene` mechanics), play to victory or defeat, see a win/lose screen, then quit.

**Architecture:** Strangler-fig. Add a thin scene router (`Game.hx` slim rewrite), a `MissionDef` data layer, and an adapter that emits `Army`/`CreatureStack` so the **existing** `BattleScene` runs unchanged. No combat-engine surgery in this phase. `BattleGrid` stays 24×16; `seedTerrain` keeps randomizing; `deploy` keeps stack-based placement.

**Tech Stack:** Haxe 4.x, Heaps engine, `hxd.App` lifecycle. Tests are standalone main classes invoked via `--interp` (matching `test_tactical.hxml`).

**Reference specs:**
- Pivot design: `docs/superpowers/specs/2026-05-09-aw-pivot-design.md`
- Combat model: `docs/superpowers/specs/2026-05-05-aw-combat-system-design.md`
- AW source: `docs/advance_wars_combat_system_spec.md`

**Verified existing API surfaces (read before editing):**
- `BattleScene.new(req:CombatRequest)` — builds grid, seeds terrain, deploys units. `seedTerrain` and `deploy` are not pluggable in Phase 1.
- `BattleScene.isResolved():Bool`, `BattleScene.buildResult():CombatResult`, `BattleScene.winner():Null<Side>` already exist.
- `BattleScene.tick():Void` (no args). Input is dispatched separately via `tickCamera(mx,my)`, `pixelToCell(mx,my)`, `setHover(cx,cy)`, `commitClick(cx,cy)`, `pickActionMenu(idx)`, `cancelPreview()`, `endSideTurn()`, `toggleSpellMode()`.
- `BattleRenderer.render(battle, screen, mouseX, mouseY)`, `BattleRenderer.hitTestEndTurnButton(battle, mx, my):Bool`, `BattleRenderer.hitTestActionMenu(battle, mx, my):Int`.
- `CombatRequest.new(attacker:Army, defender:Army, terrain:TerrainType, ?attackerHero, ?defenderHero, canFlee=false, canSurrender=false, fogOfWar=false)`.
- `Army.new(?stacks:Array<CreatureStack>)`, `CreatureStack.new(creature:Creature, count:Int)`, `Creature.new(id, name, hp, isLarge=false, tier=1)`.
- `Creatures` registry (`Creatures.PIKEMAN`, `ARCHER`, `GOBLIN`, `WOLF`, `SWORDSMAN`, `CAVALIER`) — `Creatures.init()` must be called once before use.
- `TacticalUnitMapping.fromCreature(c):TacticalUnitType` exists (forward direction). Phase 1 needs the inverse.
- `MapTile.TerrainType` enum (referenced as `Grass`, `Road`, `Dirt` in `BattleScene.baseTerrainFor`).
- `CombatDirector.tick(input)` (lines 56-99) is the canonical input-routing loop — Phase 1 mirrors it minus the world-coupling (heroes, players, level-ups).
- `InputHandler` has `mouseX`, `mouseY`, `leftClick.clicked`, `rightClick.clicked`, `endTurn.clicked`, `combatSpell.clicked`, `combatEndTurn.clicked`, `keys:Array<InputKey>` (each with `.clicked` and `.down`).

---

## File Plan

### New files

| File | Purpose |
|---|---|
| `src/game/Scene.hx` | Interface: `tick(input)`, `render(screen, input)`, `getTransition()`, `dispose()`. |
| `src/game/SceneTransition.hx` | Enum: `None`, `ToResult(MissionResult)`, `Quit`. (`ToBattle` and `ToCampaign` deferred to Phase 2.) |
| `src/game/scenes/BootScene.hx` | Owns a `BattleScene` for `Mission01`; runs the input-routing loop; on resolve, returns `ToResult`. |
| `src/game/scenes/ResultScreen.hx` | Renders win/lose summary; on any-key, returns `Quit`. |
| `src/game/campaign/AiPersonality.hx` | Enum stub: `Aggressive`, `Defensive`, `Balanced`. |
| `src/game/campaign/VictoryCondition.hx` | Enum: `Rout`, `CaptureHQ`, `TurnLimitSurvive(turns:Int)`. |
| `src/game/campaign/EconomyConfig.hx` | Stub class; always `null` in Phase 1. |
| `src/game/campaign/TerrainKind.hx` | Enum: `Plain`, `Forest`, `Mountain`, `Road`, `River`, `Sea`. (Phase-1.5+ honored.) |
| `src/game/campaign/UnitPlacement.hx` | Plain data: `unitType`, `x`, `y`, `hp`, `ammo`, `provisions`, `count`. (Phase 1 honors `unitType` and `count`; rest carried but unused.) |
| `src/game/campaign/SideDef.hx` | Side configuration. Phase 1 honors `id`, `displayName`, `isAi`, `units` (count + type). |
| `src/game/campaign/MissionDef.hx` | Full mission def + `build():MissionState`. |
| `src/game/campaign/MissionState.hx` | Mutable battle-time copy of MissionDef. |
| `src/game/campaign/MissionResult.hx` | `missionId`, `won`, `turnsTaken`, `unitsLost`. |
| `src/game/campaign/MissionAdapter.hx` | `MissionState → CombatRequest` (Phase 1: emits Army/CreatureStacks). |
| `src/game/campaign/TacticalUnitInverse.hx` | `TacticalUnitType → Creature` reverse of `TacticalUnitMapping`. |
| `src/game/campaign/Missions.hx` | Static registry. |
| `src/game/campaign/missions/Mission01.hx` | First mission: 3 stacks per side, win = `Rout`. Authored with full Phase-1.5 schema (positions, hp, etc.) but Phase 1 only reads type+count. |
| `test/MissionDefTest.hx` | Unit tests: validation, build round-trip, adapter shape. |
| `test_mission.hxml` | Test runner. |

### Modified files

- `src/game/Game.hx` — replaced wholesale with a thin scene router.

### Files NOT touched in Phase 1

All files in `src/game/exploration/*`, `src/game/render/AdventureRenderer.hx`, `MapObjectRenderer.hx`, `src/game/screen/TownScreen.hx`, `LevelUpScreen.hx`, `TitleMenu.hx`, `src/game/core/TurnManager.hx`, `GameState.hx`, `Player.hx`, `Resources.hx`, `src/game/combat/CombatDirector.hx`, `src/game/SaveLoad.hx`. They stay compilable; the slim `Game.hx` no longer imports them. Phase 2 deletes them.

---

## Task 1: Scene types and mission data primitives

**Files:**
- Create: `src/game/Scene.hx`
- Create: `src/game/SceneTransition.hx`
- Create: `src/game/campaign/AiPersonality.hx`
- Create: `src/game/campaign/VictoryCondition.hx`
- Create: `src/game/campaign/EconomyConfig.hx`
- Create: `src/game/campaign/TerrainKind.hx`

These are leaf types with no internal dependencies. Bundling into one task.

- [ ] **Step 1: Create `src/game/SceneTransition.hx`**

```haxe
package game;

import game.campaign.MissionResult;

enum SceneTransition {
	None;
	ToResult(result:MissionResult);
	Quit;
}
```

- [ ] **Step 2: Create `src/game/Scene.hx`**

```haxe
package game;

import engine.gfx.Screen;

interface Scene {
	function tick(input:InputHandler):Void;
	function render(screen:Screen, input:InputHandler):Void;
	function getTransition():SceneTransition;
	function dispose():Void;
}
```

- [ ] **Step 3: Create `src/game/campaign/AiPersonality.hx`**

```haxe
package game.campaign;

enum AiPersonality {
	Aggressive;
	Defensive;
	Balanced;
}
```

- [ ] **Step 4: Create `src/game/campaign/VictoryCondition.hx`**

```haxe
package game.campaign;

enum VictoryCondition {
	Rout;
	CaptureHQ;
	TurnLimitSurvive(turns:Int);
}
```

- [ ] **Step 5: Create `src/game/campaign/EconomyConfig.hx`**

```haxe
package game.campaign;

class EconomyConfig {
	public var startingFunds:Int;
	public var fundsPerCity:Int;

	public function new(startingFunds:Int = 0, fundsPerCity:Int = 1000) {
		this.startingFunds = startingFunds;
		this.fundsPerCity = fundsPerCity;
	}
}
```

- [ ] **Step 6: Create `src/game/campaign/TerrainKind.hx`**

```haxe
package game.campaign;

enum TerrainKind {
	Plain;
	Forest;
	Mountain;
	Road;
	River;
	Sea;
}
```

- [ ] **Step 7: Verify compile**

Run: `haxe build.hxml`
Expected: build is still red on `Game.hx` (which we haven't touched yet) but errors should not originate in any of the new files. Inspect the error list — if any error mentions one of the files created in this task, fix it.

If the only errors are in pre-existing files unrelated to this task, that's expected for the strangler-fig staging. Do not commit yet (wait for Task 2).

---

## Task 2: UnitPlacement, SideDef, MissionDef, MissionState, MissionResult

**Files:**
- Create: `src/game/campaign/UnitPlacement.hx`
- Create: `src/game/campaign/SideDef.hx`
- Create: `src/game/campaign/MissionState.hx`
- Create: `src/game/campaign/MissionDef.hx`
- Create: `src/game/campaign/MissionResult.hx`

- [ ] **Step 1: Create `src/game/campaign/UnitPlacement.hx`**

`count` is the new field added per the spec's Phase 1 staging — it's how Mission01 specifies the legacy `CreatureStack` size for a tactical unit. `hp`, `ammo`, `provisions` defaults of `-1` mean "use unit-def defaults"; in Phase 1 they're ignored entirely.

```haxe
package game.campaign;

import game.combat.TacticalUnitType;

class UnitPlacement {
	public var unitType:TacticalUnitType;
	public var x:Int;
	public var y:Int;
	public var hp:Int;          // Phase 1.5+; 1-100
	public var ammo:Int;        // Phase 1.5+; -1 = use unit-def default
	public var provisions:Int;  // Phase 1.5+; -1 = use unit-def default
	public var count:Int;       // Phase 1: stack size for legacy deployment

	public function new(unitType:TacticalUnitType, x:Int, y:Int,
	                    hp:Int = 100, ammo:Int = -1, provisions:Int = -1,
	                    count:Int = 10) {
		this.unitType = unitType;
		this.x = x;
		this.y = y;
		this.hp = hp;
		this.ammo = ammo;
		this.provisions = provisions;
		this.count = count;
	}
}
```

- [ ] **Step 2: Create `src/game/campaign/SideDef.hx`**

```haxe
package game.campaign;

class SideDef {
	public var id:String;
	public var displayName:String;
	public var isAi:Bool;
	public var units:Array<UnitPlacement>;
	public var startingFunds:Int;
	public var ownedTiles:Array<{x:Int, y:Int}>;

	public function new(id:String, displayName:String, isAi:Bool,
	                    units:Array<UnitPlacement>,
	                    startingFunds:Int = 0,
	                    ?ownedTiles:Array<{x:Int, y:Int}>) {
		this.id = id;
		this.displayName = displayName;
		this.isAi = isAi;
		this.units = units;
		this.startingFunds = startingFunds;
		this.ownedTiles = (ownedTiles == null) ? [] : ownedTiles;
	}
}
```

- [ ] **Step 3: Create `src/game/campaign/MissionState.hx`**

```haxe
package game.campaign;

import game.exploration.MapTile.TerrainType;

class MissionState {
	public var missionId:String;
	public var mapWidth:Int;
	public var mapHeight:Int;
	public var terrain:Array<Array<TerrainKind>>;
	public var legacyTerrain:TerrainType;
	public var sides:Array<SideDef>;
	public var victory:VictoryCondition;
	public var turnNumber:Int;

	public function new(missionId:String, mapWidth:Int, mapHeight:Int,
	                    terrain:Array<Array<TerrainKind>>,
	                    legacyTerrain:TerrainType,
	                    sides:Array<SideDef>,
	                    victory:VictoryCondition) {
		this.missionId = missionId;
		this.mapWidth = mapWidth;
		this.mapHeight = mapHeight;
		this.terrain = terrain;
		this.legacyTerrain = legacyTerrain;
		this.sides = sides;
		this.victory = victory;
		this.turnNumber = 1;
	}
}
```

- [ ] **Step 4: Create `src/game/campaign/MissionDef.hx`**

```haxe
package game.campaign;

import game.exploration.MapTile.TerrainType;

class MissionDef {
	public var id:String;
	public var displayName:String;
	public var briefing:String;
	public var mapWidth:Int;
	public var mapHeight:Int;
	public var terrain:Array<Array<TerrainKind>>;
	public var legacyTerrain:TerrainType;
	public var sides:Array<SideDef>;
	public var victory:VictoryCondition;
	public var economy:Null<EconomyConfig>;
	public var aiHint:AiPersonality;

	public function new(id:String, displayName:String, briefing:String,
	                    mapWidth:Int, mapHeight:Int,
	                    terrain:Array<Array<TerrainKind>>,
	                    legacyTerrain:TerrainType,
	                    sides:Array<SideDef>,
	                    victory:VictoryCondition,
	                    ?economy:EconomyConfig,
	                    aiHint:AiPersonality = Balanced) {
		this.id = id;
		this.displayName = displayName;
		this.briefing = briefing;
		this.mapWidth = mapWidth;
		this.mapHeight = mapHeight;
		this.terrain = terrain;
		this.legacyTerrain = legacyTerrain;
		this.sides = sides;
		this.victory = victory;
		this.economy = economy;
		this.aiHint = aiHint;
	}

	public function build():MissionState {
		var terrainCopy:Array<Array<TerrainKind>> = [];
		for (row in terrain) terrainCopy.push(row.copy());
		var sidesCopy:Array<SideDef> = [];
		for (s in sides) {
			var unitsCopy:Array<UnitPlacement> = [];
			for (u in s.units) unitsCopy.push(new UnitPlacement(u.unitType, u.x, u.y, u.hp, u.ammo, u.provisions, u.count));
			sidesCopy.push(new SideDef(s.id, s.displayName, s.isAi, unitsCopy, s.startingFunds, s.ownedTiles.copy()));
		}
		return new MissionState(id, mapWidth, mapHeight, terrainCopy, legacyTerrain, sidesCopy, victory);
	}

	// Returns first error string, or null if valid. Phase 1 validation only checks
	// fields it actually consumes plus a few sanity bounds for forward compat.
	public function validate():Null<String> {
		if (sides.length < 2) return 'mission must have at least 2 sides';
		var seenIds = new Map<String, Bool>();
		for (s in sides) {
			if (seenIds.exists(s.id)) return 'duplicate side id ${s.id}';
			seenIds.set(s.id, true);
			if (s.units.length == 0) return 'side ${s.id} has no units';
			for (u in s.units) {
				if (u.count <= 0) return 'unit count must be positive (side ${s.id})';
				if (u.hp < 1 || u.hp > 100) return 'unit hp ${u.hp} out of range 1..100 (side ${s.id})';
			}
		}
		// Phase-1.5+ position/dimension checks (deferred — only enforced when those
		// fields are actually honored). Skip for now.
		return null;
	}
}
```

- [ ] **Step 5: Create `src/game/campaign/MissionResult.hx`**

```haxe
package game.campaign;

class MissionResult {
	public var missionId:String;
	public var won:Bool;
	public var turnsTaken:Int;
	public var unitsLost:Int;

	public function new(missionId:String, won:Bool, turnsTaken:Int, unitsLost:Int) {
		this.missionId = missionId;
		this.won = won;
		this.turnsTaken = turnsTaken;
		this.unitsLost = unitsLost;
	}
}
```

- [ ] **Step 6: Verify these files compile in isolation**

Run: `haxe -cp src -main game.campaign.MissionDef --interp`
Expected: program compiles and exits 0 (no main method to run, but type-checks).

If the project-wide build fails on Game.hx, that's fine. Errors specific to the campaign types must be fixed before continuing.

- [ ] **Step 7: Commit Tasks 1 + 2 together**

```bash
git add src/game/Scene.hx src/game/SceneTransition.hx \
        src/game/campaign/AiPersonality.hx src/game/campaign/VictoryCondition.hx \
        src/game/campaign/EconomyConfig.hx src/game/campaign/TerrainKind.hx \
        src/game/campaign/UnitPlacement.hx src/game/campaign/SideDef.hx \
        src/game/campaign/MissionState.hx src/game/campaign/MissionDef.hx \
        src/game/campaign/MissionResult.hx
git commit -m "feat(campaign): scaffold MissionDef pipeline + Scene interface"
```

---

## Task 3: Inverse TacticalUnitMapping helper

**Files:**
- Create: `src/game/campaign/TacticalUnitInverse.hx`

`TacticalUnitMapping.fromCreature(c)` exists. Phase 1's adapter needs the inverse: given a `TacticalUnitType`, return a `Creature` (and a default stack count) appropriate for legacy deployment. Mappings reuse the existing creatures so the legacy battle scene's behavior is unchanged.

- [ ] **Step 1: Create `src/game/campaign/TacticalUnitInverse.hx`**

The mapping mirrors `TacticalUnitMapping.fromCreature`:

| TacticalUnitType | Creature | Default stack count |
|---|---|---|
| `LightInfantry` | `Creatures.PIKEMAN` | 30 |
| `Catapult` | `Creatures.ARCHER` | 20 |
| `Scout` | `Creatures.WOLF` | 15 |
| `Cavalry` | `Creatures.SWORDSMAN` | 20 |
| `HeavyCavalry` | `Creatures.CAVALIER` | 8 |
| anything else | `Creatures.PIKEMAN` | 30 (fallback, matches `fromCreature`'s default) |

Default counts match what the legacy `buildTestRequest` uses for those creatures (50 PIKEMAN / 20 ARCHER / 60 GOBLIN / 10 WOLF), scaled down so a small mission isn't a slugfest.

```haxe
package game.campaign;

import game.combat.Creature;
import game.combat.Creatures;
import game.combat.TacticalUnitType;

class TacticalUnitInverse {
	public static function toCreature(type:TacticalUnitType):Creature {
		Creatures.init();
		return switch (type) {
			case LightInfantry: Creatures.PIKEMAN;
			case Catapult:      Creatures.ARCHER;
			case Scout:         Creatures.WOLF;
			case Cavalry:       Creatures.SWORDSMAN;
			case HeavyCavalry:  Creatures.CAVALIER;
			default:            Creatures.PIKEMAN;
		}
	}

	public static function defaultCount(type:TacticalUnitType):Int {
		return switch (type) {
			case LightInfantry: 30;
			case Catapult:      20;
			case Scout:         15;
			case Cavalry:       20;
			case HeavyCavalry:  8;
			default:            30;
		}
	}
}
```

- [ ] **Step 2: Verify the `TacticalUnitType` constructors named above all exist**

Run: `grep -E "LightInfantry|Catapult|Scout|Cavalry|HeavyCavalry" src/game/combat/TacticalUnitType.hx`
Expected: each name appears as an enum constructor.

If any name is wrong, update the mapping. Do not invent constructors.

- [ ] **Step 3: Commit**

```bash
git add src/game/campaign/TacticalUnitInverse.hx
git commit -m "feat(campaign): TacticalUnitInverse maps tactical types to legacy creatures"
```

---

## Task 4: MissionAdapter — MissionState → CombatRequest

**Files:**
- Create: `src/game/campaign/MissionAdapter.hx`

The Phase 1 adapter walks `MissionState.sides`, derives a `CreatureStack` for each `UnitPlacement` (one stack per placement), and bundles them into per-side `Army`s. The result is a `CombatRequest` consumable by the existing `BattleScene` constructor. The adapter also returns the resolved `attackerSideId` / `defenderSideId` so the result-mapping can label the win correctly.

Phase 1 always treats `sides[0]` as attacker and `sides[1]` as defender (matching the BattleScene convention). Missions with >2 sides are rejected — Phase 1 supports two sides only. The `Mission01.validate()` in Task 2 enforces this only loosely; the adapter enforces it strictly.

- [ ] **Step 1: Create `src/game/campaign/MissionAdapter.hx`**

```haxe
package game.campaign;

import game.campaign.MissionState;
import game.combat.Army;
import game.combat.CombatRequest;
import game.combat.CreatureStack;

typedef MissionBattleSetup = {
	request:CombatRequest,
	attackerIsAi:Bool,
	defenderIsAi:Bool,
	attackerSideId:String,
	defenderSideId:String,
	attackerInitialUnits:Int,
	defenderInitialUnits:Int,
};

class MissionAdapter {
	public static function setup(state:MissionState):MissionBattleSetup {
		if (state.sides.length != 2) {
			throw 'MissionAdapter Phase 1 requires exactly 2 sides; got ${state.sides.length}';
		}
		var attackerSide = state.sides[0];
		var defenderSide = state.sides[1];

		var attackerStacks:Array<CreatureStack> = [];
		for (u in attackerSide.units) {
			var creature = TacticalUnitInverse.toCreature(u.unitType);
			var count = (u.count > 0) ? u.count : TacticalUnitInverse.defaultCount(u.unitType);
			attackerStacks.push(new CreatureStack(creature, count));
		}

		var defenderStacks:Array<CreatureStack> = [];
		for (u in defenderSide.units) {
			var creature = TacticalUnitInverse.toCreature(u.unitType);
			var count = (u.count > 0) ? u.count : TacticalUnitInverse.defaultCount(u.unitType);
			defenderStacks.push(new CreatureStack(creature, count));
		}

		var request = new CombatRequest(
			new Army(attackerStacks),
			new Army(defenderStacks),
			state.legacyTerrain,
			null, null,
			false, false, false
		);

		return {
			request: request,
			attackerIsAi: attackerSide.isAi,
			defenderIsAi: defenderSide.isAi,
			attackerSideId: attackerSide.id,
			defenderSideId: defenderSide.id,
			attackerInitialUnits: attackerSide.units.length,
			defenderInitialUnits: defenderSide.units.length,
		};
	}
}
```

- [ ] **Step 2: Commit**

```bash
git add src/game/campaign/MissionAdapter.hx
git commit -m "feat(campaign): MissionAdapter emits CombatRequest from MissionState"
```

---

## Task 5: Missions registry and Mission01

**Files:**
- Create: `src/game/campaign/Missions.hx`
- Create: `src/game/campaign/missions/Mission01.hx`

Mission01 is authored with the **full** Phase-1.5 schema (positions, terrain grid, HP). Phase 1's adapter ignores the position/HP/terrain-grid parts; Mission01's data stays forward-compatible.

- [ ] **Step 1: Create `src/game/campaign/Missions.hx`**

```haxe
package game.campaign;

import game.campaign.missions.Mission01;

class Missions {
	static var registry:Map<String, MissionDef>;

	public static function init():Void {
		if (registry != null) return;
		registry = new Map<String, MissionDef>();
		register(Mission01.get());
	}

	public static function register(def:MissionDef):Void {
		if (registry == null) registry = new Map<String, MissionDef>();
		registry.set(def.id, def);
	}

	public static function get(id:String):Null<MissionDef> {
		init();
		return registry.get(id);
	}

	public static function all():Array<MissionDef> {
		init();
		return [for (k in registry.keys()) registry.get(k)];
	}
}
```

- [ ] **Step 2: Create `src/game/campaign/missions/Mission01.hx`**

```haxe
package game.campaign.missions;

import game.campaign.AiPersonality;
import game.campaign.MissionDef;
import game.campaign.SideDef;
import game.campaign.TerrainKind;
import game.campaign.UnitPlacement;
import game.campaign.VictoryCondition;
import game.combat.TacticalUnitType;
import game.exploration.MapTile.TerrainType;

class Mission01 {
	static var cached:MissionDef;

	public static function get():MissionDef {
		if (cached == null) cached = build();
		return cached;
	}

	static function build():MissionDef {
		// Phase 1.5+ authored data: 12x8 with a river and forests.
		// Phase 1 ignores all of this and uses BattleGrid.W/H + random terrain.
		var W = 12, H = 8;
		var terrain:Array<Array<TerrainKind>> = [for (_ in 0...H) [for (_ in 0...W) Plain]];
		for (y in 0...H) terrain[y][5] = River;
		terrain[2][5] = Road;
		terrain[5][5] = Road;
		terrain[1][2] = Forest;
		terrain[6][2] = Forest;
		terrain[1][9] = Forest;
		terrain[6][9] = Forest;

		// Positions are ignored in Phase 1; only `unitType` and `count` matter.
		// Counts are deliberately small for a quick first mission.
		var player = new SideDef("player", "Northmen", false, [
			new UnitPlacement(LightInfantry, 1, 3, 100, -1, -1, 20),
			new UnitPlacement(LightInfantry, 1, 4, 100, -1, -1, 20),
			new UnitPlacement(Cavalry,        2, 3, 100, -1, -1, 12),
		]);
		var enemy = new SideDef("enemy", "Goblins", true, [
			new UnitPlacement(LightInfantry, 10, 3, 100, -1, -1, 20),
			new UnitPlacement(LightInfantry, 10, 4, 100, -1, -1, 20),
			new UnitPlacement(Cavalry,        9, 4, 100, -1, -1, 12),
		]);

		return new MissionDef(
			"mission01",
			"First Crossing",
			"A goblin warband raids the east bank. Cross the river and rout them.",
			W, H,
			terrain,
			TerrainType.Grass,    // Phase 1 legacy fallback
			[player, enemy],
			Rout,
			null,
			Balanced
		);
	}
}
```

- [ ] **Step 3: Verify the new files compile**

Run: `haxe -cp src -main game.campaign.Missions --interp`
Expected: exits 0.

- [ ] **Step 4: Commit**

```bash
git add src/game/campaign/Missions.hx src/game/campaign/missions/Mission01.hx
git commit -m "feat(campaign): Missions registry + Mission01 (First Crossing)"
```

---

## Task 6: Tests for MissionDef + MissionAdapter

**Files:**
- Create: `test/MissionDefTest.hx`
- Create: `test_mission.hxml`

- [ ] **Step 1: Create `test_mission.hxml`**

```hxml
-cp src
-cp test
-main MissionDefTest
--interp
```

- [ ] **Step 2: Write the failing test**

```haxe
import game.campaign.MissionAdapter;
import game.campaign.MissionDef;
import game.campaign.SideDef;
import game.campaign.TerrainKind;
import game.campaign.UnitPlacement;
import game.campaign.VictoryCondition;
import game.campaign.AiPersonality;
import game.campaign.missions.Mission01;
import game.combat.TacticalUnitType;
import game.exploration.MapTile.TerrainType;

class MissionDefTest {
	static var failures:Int = 0;

	static function assertEquals<T>(expected:T, actual:T, label:String):Void {
		if (expected != actual) {
			Sys.println('FAIL [$label]: expected $expected, got $actual');
			failures++;
		} else {
			Sys.println('PASS [$label]');
		}
	}

	static function assertTrue(cond:Bool, label:String):Void {
		if (!cond) {
			Sys.println('FAIL [$label]');
			failures++;
		} else {
			Sys.println('PASS [$label]');
		}
	}

	static function assertNull(value:Dynamic, label:String):Void {
		if (value != null) {
			Sys.println('FAIL [$label]: expected null, got $value');
			failures++;
		} else {
			Sys.println('PASS [$label]');
		}
	}

	public static function main():Void {
		testMission01Validates();
		testMission01Build();
		testValidateRejectsTooFewSides();
		testValidateRejectsZeroCount();
		testValidateRejectsHpOutOfRange();
		testBuildIsDefensive();
		testAdapterProducesArmies();
		testAdapterPropagatesAiFlag();
		Sys.println('---');
		if (failures > 0) {
			Sys.println('$failures FAILURE(S)');
			Sys.exit(1);
		} else {
			Sys.println('All tests passed.');
		}
	}

	static function testMission01Validates():Void {
		var def = Mission01.get();
		assertNull(def.validate(), 'Mission01 validates clean');
	}

	static function testMission01Build():Void {
		var state = Mission01.get().build();
		assertEquals("mission01", state.missionId, 'state has mission id');
		assertEquals(2, state.sides.length, 'two sides');
		assertEquals(3, state.sides[0].units.length, 'player has 3 units');
		assertEquals(3, state.sides[1].units.length, 'enemy has 3 units');
		assertEquals(1, state.turnNumber, 'turn starts at 1');
	}

	static function testValidateRejectsTooFewSides():Void {
		var def = new MissionDef("bad", "Bad", "", 4, 4,
			[for (_ in 0...4) [for (_ in 0...4) TerrainKind.Plain]],
			TerrainType.Grass,
			[new SideDef("a", "A", false, [new UnitPlacement(TacticalUnitType.LightInfantry, 0, 0)])],
			Rout);
		assertTrue(def.validate() != null, 'single-side mission rejected');
	}

	static function testValidateRejectsZeroCount():Void {
		var def = new MissionDef("bad", "Bad", "", 4, 4,
			[for (_ in 0...4) [for (_ in 0...4) TerrainKind.Plain]],
			TerrainType.Grass,
			[
				new SideDef("a", "A", false, [new UnitPlacement(TacticalUnitType.LightInfantry, 0, 0, 100, -1, -1, 0)]),
				new SideDef("b", "B", true,  [new UnitPlacement(TacticalUnitType.LightInfantry, 1, 1)]),
			],
			Rout);
		assertTrue(def.validate() != null, 'count=0 rejected');
	}

	static function testValidateRejectsHpOutOfRange():Void {
		var def = new MissionDef("bad", "Bad", "", 4, 4,
			[for (_ in 0...4) [for (_ in 0...4) TerrainKind.Plain]],
			TerrainType.Grass,
			[
				new SideDef("a", "A", false, [new UnitPlacement(TacticalUnitType.LightInfantry, 0, 0, 0)]),
				new SideDef("b", "B", true,  [new UnitPlacement(TacticalUnitType.LightInfantry, 1, 1)]),
			],
			Rout);
		assertTrue(def.validate() != null, 'hp=0 rejected');
	}

	static function testBuildIsDefensive():Void {
		var def = Mission01.get();
		var s1 = def.build();
		var s2 = def.build();
		s1.terrain[0][0] = TerrainKind.Sea;
		assertTrue(s1.terrain[0][0] != s2.terrain[0][0], 'build returns independent state');
	}

	static function testAdapterProducesArmies():Void {
		var state = Mission01.get().build();
		var setup = MissionAdapter.setup(state);
		assertTrue(setup.request != null, 'request produced');
		assertEquals(3, setup.request.attacker.stacks.length, '3 attacker stacks');
		assertEquals(3, setup.request.defender.stacks.length, '3 defender stacks');
		assertEquals("player", setup.attackerSideId, 'attacker labelled "player"');
		assertEquals("enemy",  setup.defenderSideId, 'defender labelled "enemy"');
	}

	static function testAdapterPropagatesAiFlag():Void {
		var state = Mission01.get().build();
		var setup = MissionAdapter.setup(state);
		assertEquals(false, setup.attackerIsAi, 'attacker is human');
		assertEquals(true,  setup.defenderIsAi, 'defender is AI');
	}
}
```

- [ ] **Step 3: Run tests**

Run: `haxe test_mission.hxml`
Expected output ends with `All tests passed.` and exit 0.

If any test fails: read the failure message, identify whether the test or the implementation is wrong, fix the smaller-scope problem.

- [ ] **Step 4: Commit**

```bash
git add test/MissionDefTest.hx test_mission.hxml
git commit -m "test(campaign): MissionDef validation + MissionAdapter shape"
```

---

## Task 7: BootScene — owns the BattleScene, runs the input loop

**Files:**
- Create: `src/game/scenes/BootScene.hx`

`BootScene` reproduces `CombatDirector.tick(input)`'s input-routing loop (lines 56-99) without the world-coupling. On battle resolution, it builds a `MissionResult` from the `CombatResult` and signals `ToResult`.

The mapping CombatResult → MissionResult:
- `won = (winner == Attacker)` — Mission01 has the player as attacker (sides[0]).
- `turnsTaken = battle's turn count` — Phase 1 doesn't track turns explicitly; use `1` as a placeholder (the phase docs flag this as a Phase-1-known-limitation).
- `unitsLost = attackerInitial - attackerStacksSurviving`.

- [ ] **Step 1: Create `src/game/scenes/BootScene.hx`**

```haxe
package game.scenes;

import engine.gfx.Screen;
import game.InputHandler;
import game.Scene;
import game.SceneTransition;
import game.campaign.MissionAdapter;
import game.campaign.MissionResult;
import game.campaign.Missions;
import game.campaign.missions.Mission01;
import game.combat.BattleScene;
import game.combat.Side;
import game.render.BattleRenderer;

class BootScene implements Scene {
	var battle:BattleScene;
	var missionId:String;
	var attackerInitialStacks:Int;
	var pendingTransition:SceneTransition = SceneTransition.None;
	var resolvedDismissed:Bool = false;

	public function new() {
		Missions.init();
		var def = Mission01.get();
		var state = def.build();
		var setup = MissionAdapter.setup(state);

		battle = new BattleScene(setup.request);
		battle.isAttackerAI = setup.attackerIsAi;
		battle.isDefenderAI = setup.defenderIsAi;
		missionId = state.missionId;
		attackerInitialStacks = setup.request.attacker.stacks.length;
	}

	public function tick(input:InputHandler):Void {
		if (pendingTransition != SceneTransition.None) return;
		if (battle == null) return;

		battle.tickCamera(input.mouseX, input.mouseY);
		var hover = battle.pixelToCell(input.mouseX, input.mouseY);
		battle.setHover(hover.x, hover.y);

		var endTurnButtonClicked = input.leftClick.clicked
			&& BattleRenderer.hitTestEndTurnButton(battle, input.mouseX, input.mouseY);

		if (battle.isResolved()) {
			var autoDismiss = battle.isAttackerAI;
			if (autoDismiss || input.endTurn.clicked || endTurnButtonClicked) {
				var result = battle.buildResult();
				pendingTransition = SceneTransition.ToResult(toMissionResult(result));
				resolvedDismissed = true;
				return;
			}
			// Even when waiting for player to dismiss, keep ticking so animations finish.
			battle.tick();
			return;
		}

		if (input.rightClick.clicked) battle.cancelPreview();

		if (input.leftClick.clicked && !endTurnButtonClicked) {
			var menuIdx = BattleRenderer.hitTestActionMenu(battle, input.mouseX, input.mouseY);
			if (menuIdx >= 0) {
				battle.pickActionMenu(menuIdx);
			} else {
				var click = battle.pixelToCell(input.mouseX, input.mouseY);
				battle.commitClick(click.x, click.y);
			}
		}
		if (input.combatSpell.clicked) battle.toggleSpellMode();
		if (input.combatEndTurn.clicked || endTurnButtonClicked) battle.endSideTurn();

		battle.tick();
	}

	public function render(screen:Screen, input:InputHandler):Void {
		if (battle == null) return;
		BattleRenderer.render(battle, screen, input.mouseX, input.mouseY);
	}

	public function getTransition():SceneTransition {
		return pendingTransition;
	}

	public function dispose():Void {
		battle = null;
	}

	function toMissionResult(r:game.combat.CombatResult):MissionResult {
		var won = (r.winner == Side.Attacker);
		var stacksSurviving = r.attackerSurvivors.stacks.length;
		var unitsLost = attackerInitialStacks - stacksSurviving;
		if (unitsLost < 0) unitsLost = 0;
		// Phase 1 doesn't track elapsed turns from the battle; placeholder.
		var turnsTaken = 1;
		return new MissionResult(missionId, won, turnsTaken, unitsLost);
	}
}
```

- [ ] **Step 2: Verify compile in isolation**

Run: `haxe -cp src -main game.scenes.BootScene --interp`
Expected: type-checks cleanly. (The class needs Heaps types but `--interp` won't run the constructor since there's no main; we're just checking the source compiles.)

If errors mention `BattleRenderer.hitTestEndTurnButton` or `hitTestActionMenu`: `grep -n "hitTestEndTurnButton\|hitTestActionMenu" src/game/render/BattleRenderer.hx` to verify the names. Adjust if different.

- [ ] **Step 3: Commit**

```bash
git add src/game/scenes/BootScene.hx
git commit -m "feat(scenes): BootScene boots Mission01 and routes input to BattleScene"
```

---

## Task 8: ResultScreen

**Files:**
- Create: `src/game/scenes/ResultScreen.hx`

A minimal full-screen overlay: black background, "VICTORY" or "DEFEAT" headline, mission stats, "Press any key to quit" prompt. Any-key dismisses → `Quit`.

The any-key detection uses `InputHandler.keys[i].clicked` across all tracked keys. We also arm-on-release first so a held key from the prior scene doesn't immediately dismiss.

- [ ] **Step 1: Create `src/game/scenes/ResultScreen.hx`**

```haxe
package game.scenes;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import game.InputHandler;
import game.Layout;
import game.Scene;
import game.SceneTransition;
import game.campaign.MissionResult;

class ResultScreen implements Scene {
	var result:MissionResult;
	var pendingTransition:SceneTransition = SceneTransition.None;
	var armed:Bool = false;

	public function new(result:MissionResult) {
		this.result = result;
	}

	public function tick(input:InputHandler):Void {
		if (pendingTransition != SceneTransition.None) return;

		if (!armed) {
			// Wait for a tick where no tracked key is held.
			var anyDown = false;
			for (k in input.keys) if (k.down) { anyDown = true; break; }
			if (!anyDown) armed = true;
			return;
		}

		for (k in input.keys) {
			if (k.clicked) {
				pendingTransition = SceneTransition.Quit;
				return;
			}
		}
	}

	public function render(screen:Screen, input:InputHandler):Void {
		screen.fillRect(0, 0, Layout.SCREEN_W, Layout.SCREEN_H, 0xFF000000);
		var title = result.won ? "VICTORY" : "DEFEAT";
		var titleColor = result.won ? 0xFFD0FF80 : 0xFFFF8080;
		var titleX = Std.int(Layout.SCREEN_W / 2 - title.length * 4);
		Font.draw(title, screen, titleX, 80, titleColor);
		drawCentered('Mission: ${result.missionId}', screen, 120, 0xFFFFFFFF);
		drawCentered('Turns: ${result.turnsTaken}',     screen, 140, 0xFFFFFFFF);
		drawCentered('Units lost: ${result.unitsLost}', screen, 160, 0xFFFFFFFF);
		drawCentered("Press any key to quit", screen, Layout.SCREEN_H - 40, 0xFF888888);
	}

	function drawCentered(msg:String, screen:Screen, y:Int, col:Int):Void {
		Font.draw(msg, screen, Std.int(Layout.SCREEN_W / 2 - msg.length * 4), y, col);
	}

	public function getTransition():SceneTransition {
		return pendingTransition;
	}

	public function dispose():Void {}
}
```

- [ ] **Step 2: Verify Font.draw signature**

`grep -n "public static function draw" src/engine/gfx/Font.hx`
Expected: `draw(msg:String, screen:Screen, x:Int, y:Int, col:Int)` — matches what's used. If not, adjust ResultScreen.

`grep -n "public static inline var SCREEN_W\|SCREEN_H" src/game/Layout.hx`
Expected: both constants exist. If not, add them or use the Engine's `WIDTH`/`HEIGHT` constants instead.

- [ ] **Step 3: Verify Screen.fillRect**

`grep -n "fillRect" src/engine/gfx/Screen.hx`
Expected: `public function fillRect(x:Int, y:Int, w:Int, h:Int, rgba:Int):Void` (added in the recent Chrome work). If missing, the spec lists it as added, so check the relevant commit didn't get reverted.

- [ ] **Step 4: Commit**

```bash
git add src/game/scenes/ResultScreen.hx
git commit -m "feat(scenes): ResultScreen with win/lose summary"
```

---

## Task 9: Replace Game.hx with thin scene router

**Files:**
- Modify: `src/game/Game.hx` (full rewrite)

This is the milestone. The new `Game.hx`:
1. Preserves engine bootstrap (atlas loading, font init, ChromeText TTF, screen init, window centering).
2. Drops world/hero/director construction.
3. Owns one `Scene` field, ticks it, applies the returned `SceneTransition`.

- [ ] **Step 1: Read and snapshot the existing Game.hx bootstrap section**

`sed -n '78,170p' src/game/Game.hx` — read lines 78–170. This is the engine bootstrap. Identify:
- Every atlas loaded.
- The font init sequence (Font.init, ChromeText TTF).
- Screen init.
- Window title and centering.

You will copy these verbatim into the new Game.hx. Do not skip atlases — the BattleRenderer needs them.

- [ ] **Step 2: Write the new Game.hx**

```haxe
package game;

import engine.Engine;
import engine.gfx.AtlasLoader;
import engine.gfx.ChromeText;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.SpriteRegistry;
import engine.gfx.ttf.RuntimeFont;
import engine.level.tile.Tile;
import hxd.Window;
import game.Scene;
import game.SceneTransition;
import game.scenes.BootScene;
import game.scenes.ResultScreen;

class Game extends Engine {
	public static inline var NAME = "Haxecraft";

	var input = new InputHandler();
	var scene:Scene;

	public var spriteRegistry:SpriteRegistry;

	public static function main() {
		hxd.Res.initLocal();
		new Game();
	}

	override function init() {
		super.init();
		var window = Window.getInstance();
		window.title = NAME;

		initScreen(Layout.SCREEN_W, Layout.SCREEN_H);

		#if hlsdl
		@:privateAccess window.window.center();
		#end

		updateDisplayScale();

		Tile.init();

		spriteRegistry = new SpriteRegistry();
		AtlasLoader.loadManifest("atlases/ui.json",       spriteRegistry);
		AtlasLoader.loadManifest("atlases/font.json",     spriteRegistry);
		AtlasLoader.loadManifest("atlases/terrain.json",  spriteRegistry);
		AtlasLoader.loadManifest("atlases/heroes.json",   spriteRegistry);
		AtlasLoader.loadManifest("atlases/items.json",    spriteRegistry);
		AtlasLoader.loadManifest("atlases/monsters.json", spriteRegistry);
		Font.init(spriteRegistry);
		screen.spriteRegistry = spriteRegistry;

		try {
			var ttf = hxd.Res.load("assets/font/mago2.ttf").entry.getBytes();
			var font = RuntimeFont.build(ttf, 12);
			ChromeText.setFont(font);
		} catch (e:Dynamic) {
			trace('[chrome-text] runtime TTF load failed ($e); using DefaultFont');
		}

		scene = new BootScene();
	}

	override public function tick() {
		super.tick();
		if (!Window.getInstance().isFocused) {
			input.releaseAll();
			return;
		}

		input.updateKeys();
		input.tick();

		if (scene == null) return;
		scene.tick(input);
		applyTransition(scene.getTransition());
	}

	override public function renderFrame() {
		gpuRenderer.beginFrame();
		ChromeText.beginFrame();

		screen.clear(0xFF000000);
		if (scene != null) scene.render(screen, input);

		ChromeText.endFrame();
		gpuRenderer.endFrame();
	}

	function applyTransition(t:SceneTransition):Void {
		switch t {
			case None:
				// keep current scene
			case ToResult(result):
				scene.dispose();
				scene = new ResultScreen(result);
			case Quit:
				scene.dispose();
				scene = null;
				hxd.System.exit();
		}
	}
}
```

> **Note:** the original Game.hx also called `renderFocusNagger()` (when window unfocused) and `renderCursor()` (software cursor overlay). Phase 1 omits both — the OS cursor is fine, and the focus nagger is unnecessary for a single-mission boot. They can be ported later if visual polish demands.

- [ ] **Step 3: Verify the bootstrap matches what was there**

`diff <(git show HEAD~5:src/game/Game.hx | sed -n '78,170p') <(sed -n '34,71p' src/game/Game.hx)` — this is approximate; the goal is to confirm:
- Same atlases loaded in the same order.
- Same TTF font path and size.
- `Layout.SCREEN_W` / `Layout.SCREEN_H` used for `initScreen`.
- `Tile.init()` still called.
- Window centering still gated on `#if hlsdl`.

If anything differs, fix it. Don't introduce new behavior in this rewrite.

- [ ] **Step 4: Verify the override targets**

Verified during plan-writing against `src/engine/Engine.hx`:
- `public function tick()` (line 50) — overridable; the original Game.hx overrides this for input + game logic.
- `public function renderFrame()` (line 54) — overridable; the original Game.hx overrides this for the render pass. The render pass MUST bracket with `gpuRenderer.beginFrame()` / `gpuRenderer.endFrame()` and `ChromeText.beginFrame()` / `endFrame()` — these are not optional. The slim Game.hx above does this correctly.
- `init`, `update(dt:Float)`, `onResize` are also overridable but the slim Game.hx does not need to touch them.

If your local Engine.hx differs from this list, match what's actually there.

- [ ] **Step 5: Build**

Run: `haxe build.hxml`

**Expected outcomes:**
- **All clean:** Phase 1 has compiled successfully.
- **Errors only in dead-weight files** (Hero, Town, World, etc.): they imported the old Game.hx-coupled stuff but should still resolve their own imports. If they don't, the most likely cause is a circular import that the old Game.hx's chain happened to resolve. Fix by deleting the dead-weight file referenced (Phase-2-deferred deletion happening early because the build forces it).
- **Errors in BootScene / ResultScreen / Game.hx itself:** signature mismatch with what the file expects. Fix the smallest-scope issue.

- [ ] **Step 6: Run focused tests**

```bash
haxe test_mission.hxml && haxe test_tactical.hxml && haxe test_scene_targeting.hxml
```

All three must succeed. If `test_tactical` or `test_scene_targeting` regress, that's an unintentional combat-engine impact — diagnose and fix without touching combat code if possible.

- [ ] **Step 7: Manual playthrough**

```bash
haxe build.hxml && hl haxecraft.hl
```

Expected:
1. Window opens, titled "Haxecraft".
2. You land in a tactical battle on the existing 24×16 grid (with random terrain — Phase 1 doesn't honor mission terrain).
3. Three Pikeman/Swordsman stacks per side (player on west, AI on east).
4. The battle plays normally — same mechanics as before.
5. When one side is routed, a press of `E` (or end-turn button) dismisses the resolved-state battle, transitioning to the result screen.
6. Result screen shows VICTORY or DEFEAT, mission id, units-lost count.
7. Pressing any key quits the application.

If any step breaks, capture the symptom and diagnose without immediately recompiling. The most likely failure is around step 5 (resolved-state input routing) — check that the `BootScene.tick` end-turn dismiss path mirrors `CombatDirector.tick` exactly.

- [ ] **Step 8: Commit**

```bash
git add src/game/Game.hx
git commit -m "refactor(game): replace Game.hx with thin scene router"
```

---

## Task 10: Status note

**Files:**
- Create: `docs/superpowers/notes/2026-05-09-mvp-a-status.md`

- [ ] **Step 1: Final verification**

```bash
haxe build.hxml \
  && haxe test_mission.hxml \
  && haxe test_tactical.hxml \
  && haxe test_scene_targeting.hxml
```

All four must succeed.

- [ ] **Step 2: Write the status note**

```markdown
# MVP A Status — 2026-05-09

Phase 1 (slim) of the AW pivot is complete. The game now boots directly into
`Mission01` (a `MissionDef` authored with the full Phase-1.5 schema) via the new
scene router and `MissionAdapter`. The existing `BattleScene` runs unchanged.

## What works
- Boot → Mission01 → BattleScene → ResultScreen → quit.
- All existing tactical combat behavior preserved.
- Tests pass: `test_mission.hxml`, `test_tactical.hxml`, `test_scene_targeting.hxml`.

## Phase 1 deliberate limitations (Phase 1.5 will lift)
- Mission01's authored 12×8 map is ignored — battle plays on `BattleGrid.W=24, H=16`.
- Mission01's authored terrain grid is ignored — `BattleScene.seedTerrain` randomizes.
- Mission01's authored unit positions are ignored — `BattleScene.deploy` places along columns 0/1 vs W-2/W-1.
- Mission01's per-unit HP / ammo / provisions are ignored — units start at full.
- `MissionResult.turnsTaken` is hardcoded to `1` (the battle scene doesn't expose elapsed turns yet).

## What's still on disk but unused (Phase 2 will delete)
- All `src/game/exploration/*`.
- `src/game/render/AdventureRenderer.hx`, `MapObjectRenderer.hx`.
- `src/game/screen/TownScreen.hx`, `LevelUpScreen.hx`, `TitleMenu.hx`.
- `src/game/core/TurnManager.hx`, `GameState.hx`, `Player.hx`, `Resources.hx`.
- `src/game/combat/CombatDirector.hx`.
- `src/game/SaveLoad.hx`.

The slim `Game.hx` no longer references any of them; they remain compilable.

## Phase 1.5 follow-ups
- Make `BattleGrid.W` / `H` instance fields, update callsites.
- Add a pre-placement path to `BattleScene` (skip `seedTerrain` / `deploy` if mission data provided).
- Honor `Mission01`'s 12×8 authored layout, terrain, and unit positions.
- Track elapsed turns in `BattleScene` and surface to `MissionResult`.

## Phase 2 follow-ups (campaign map)
- Delete dead-weight files listed above.
- Move `Pathfinder` / `MapTile` / `MapObject` to `src/game/util/`.
- Cannibalize `AdventureRenderer` → `CampaignRenderer`.
- Add `MainMenuScene`, `CampaignMapScene`, 2-node campaign.
```

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/notes/2026-05-09-mvp-a-status.md
git commit -m "docs: MVP A status — slim Phase 1 complete"
```

- [ ] **Step 4: Final state**

```bash
git log --oneline master~10..HEAD
git status
```

Expected: clean working tree. Several new commits since the merge from `aw-combat-system`.

---

## Summary

| Task | Effort | What |
|---|---|---|
| 1 | small | Scene/SceneTransition + 4 leaf enums (AiPersonality, VictoryCondition, EconomyConfig, TerrainKind). |
| 2 | medium | UnitPlacement, SideDef, MissionDef + build/validate, MissionState, MissionResult. |
| 3 | small | TacticalUnitInverse: TacticalUnitType → Creature. |
| 4 | small | MissionAdapter: MissionState → CombatRequest. |
| 5 | small | Missions registry + Mission01. |
| 6 | medium | Tests for MissionDef + adapter (8 tests via --interp). |
| 7 | medium | BootScene with input loop mirroring CombatDirector.tick. |
| 8 | small | ResultScreen. |
| 9 | medium | **Slim Game.hx (the milestone).** Build + tests + manual playthrough. |
| 10 | small | Status note. |

**Exit criterion (MVP A):** `hl haxecraft.hl` → land in battle on the existing engine → win/lose → result screen → any key → quit. All test runners green.

The existing battle's gameplay is unchanged; only the **wrapping** (entry, exit, mission identity) is new. Phase 1.5 makes Mission01 actually look like Mission01.
