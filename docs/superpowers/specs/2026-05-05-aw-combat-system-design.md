# Fantasy Tactical Combat System Design

## Context

The current combat scene already has some Advance Wars-style presentation and flow:

- One side acts at a time.
- The human player can select any unspent unit on their side.
- Movement is previewed before being committed.
- The action menu offers attack, wait, defend, and cancel choices.
- AI units act during their side turn.

The underlying combat model is still mostly HoMM-style. Units are creature stacks with `count`, `topHp`, attack and defense stats, random damage ranges, retaliation counters, shooter shots, and spell damage that kills creatures from a stack. The Advance Wars combat specification in `docs/advance_wars_combat_system_spec.md` instead describes individual units with internal HP, ammo, provisions, direct and indirect weapons, terrain cover, and matchup-table damage.

This design keeps the existing battle scene, grid rendering, click preview, action menu, and side-turn flow. It replaces the battlefield combat data and resolution with a Haxecraft-native tactical model that is mechanically equivalent to Advance Wars but uses generic historical and fantasy military terms internally. Faction-specific units can later present these roles with unique names, sprites, and variants without changing the core combat rules.

## Goals

- Represent battle units as individual tactical units rather than stack creatures.
- Use a generic tactical role roster mapped to the Advance Wars stat model for combat-relevant fields.
- Resolve damage from the base damage matrix, visual HP scaling, luck, ammo fallback, and terrain defense.
- Support direct and indirect attack rules, including counterattack eligibility.
- Keep the current interactive battle scene usable while the model changes underneath it.
- Add focused automated coverage for the new combat math and attack-rule decisions.
- Keep implementation names neutral enough to support later faction-specific unit presentation.

## Non-Goals

- Commander day-to-day bonuses, Commander Powers, power charge, and special commander luck.
- Production, income, capture, property repair, and resupply.
- Fog of War, hidden units, ambushes, and submarine dive/surface behavior.
- Transport loading and unloading.
- Weather effects.
- Full campaign, scoring, or map victory condition behavior.
- A full rewrite of the battle renderer or input flow.

The data model should leave room for these systems, but this branch should not implement them unless needed for core combat behavior.

## Architecture

Add fantasy tactical combat data under `src/game/combat/`.

`TacticalUnitType.hx` defines the supported battlefield role identifiers. It should include the full AW1-equivalent roster from this design, even if not all roles are spawned by the current game UI immediately.

`TacticalUnitDef.hx` stores static unit data: display name, cost, move points, vision, movement type, provisions, provisions-per-day, ammo, minimum range, maximum range, whether the unit is indirect, and whether it can attack after moving.

`TacticalUnitDefs.hx` exposes the unit definition table. It is the single source of truth for unit stats such as Cavalry move, Catapult range, and Interceptor target restrictions.

`WeaponTable.hx` stores attacker-versus-defender base damage. It must distinguish primary and secondary damage where the source spec provides both values. A missing matchup means the attacker cannot target that defender with that weapon.

`TerrainProfile.hx` stores combat-relevant terrain data for the battle grid: cover and movement cost by movement type. The first implementation can map the current battle grid to a simple terrain layout, with Plain as the default and future hooks for real map terrain.

`TacticalDamageModel.hx` performs deterministic, testable combat calculations. It should expose small functions for visual HP, weapon selection, base damage lookup, damage percentage calculation, damage application, and counterattack eligibility.

## Tactical Role Roster

The implementation should use generic military role names internally. Factions can later map those roles to faction-specific names and sprites.

| Source Role | Internal Role |
|-------------|---------------|
| Infantry | `LightInfantry` |
| Mech | `HeavyInfantry` |
| Recon | `Scout` |
| Tank | `Cavalry` |
| Medium Tank | `HeavyCavalry` |
| Artillery | `Catapult` |
| Rocket | `Trebuchet` |
| Anti-Air | `Ballista` |
| Missile | `SkyBallista` |
| Battle Copter | `FlyingSkirmisher` |
| Transport Copter | `AirTransport` |
| Fighter | `Interceptor` |
| Bomber | `SiegeFlier` |
| Lander | `Ferry` |
| Cruiser | `Warship` |
| Submarine | `Submersible` |
| Battleship | `Bombard` |
| APC | `SupplyWagon` |

Keep the source role mapping in documentation and tests so matchup values can be traced back to `docs/advance_wars_combat_system_spec.md`.

## Terminology

Use Haxecraft-native terms in code and UI where practical:

- `CO` becomes `Commander`.
- `CO Power` becomes `Commander Power`.
- `fuel` becomes `provisions`.
- `terrain stars` becomes `cover`.
- `Factory` becomes `Barracks`.
- `Airport` becomes `Aerie`.
- `Port` becomes `Harbor`.

Keep these established strategy terms unchanged:

- `capture`
- `Fog of War`
- `ammo`

## Battle Unit Model

Adapt `BattleUnit` to represent an individual tactical unit.

New combat fields:

- `unitType:TacticalUnitType`
- `internalHp:Int`, clamped from 0 to 100
- `ammo:Int`
- `provisions:Int`
- `movedThisAction:Bool` or equivalent action context
- derived `visualHp:Int`, computed as `ceil(internalHp / 10)` for living units

Existing grid fields remain:

- `id`
- `side`
- `x`
- `y`
- `facing`

HoMM stack fields such as `count`, `topHp`, `retaliationsLeft`, `defending`, `shotsLeft`, and stack kill logic should no longer drive combat. If any existing UI or result code still needs old fields during migration, keep the compatibility isolated at the boundary and avoid using those fields in tactical damage calculations.

## Combat Resolution

An attack resolves in this order:

1. Validate that the attacker and defender are alive.
2. Validate that the target is legal for the selected weapon and range.
3. Select the primary weapon if it has ammo and can target the defender.
4. Fall back to the secondary weapon if the primary weapon is unavailable or empty and the secondary can target the defender.
5. Calculate damage using the tactical formula equivalent to the AW formula:
   - base damage from the weapon table
   - scale by attacker visual HP divided by 10
   - apply default Commander attack modifier of 100
   - add luck from 0 to 9
   - apply default Commander defense modifier of 100
   - subtract terrain defense using defender terrain cover and defender visual HP
   - floor at zero
6. Subtract final damage from defender internal HP.
7. Clamp defender HP to zero and remove destroyed units from the grid.
8. Consume one primary ammo when a primary weapon is fired.
9. If eligible, resolve a counterattack using the defender's reduced HP after the first strike.

For this branch, Commander attack and defense modifiers are fixed at 100. Standard luck is supported, but tests should be able to pass a deterministic luck value or RNG.

## Attack Rules

Direct units can move and attack in the same action if the target is in range from the destination.

Indirect units cannot move and attack in the same action. They may attack only from their current tile, using their minimum and maximum range. `Catapult`, `Trebuchet`, `SkyBallista`, and `Bombard` are indirect.

Indirect attacks cannot be countered.

Direct attacks can be countered when:

- the defender survives the initial strike,
- the defender has a legal weapon against the attacker,
- the attacker is within the defender's range from the defender's tile,
- and the defender is not an indirect-only unit unable to counter.

Counterattack damage uses the same model with attacker and defender swapped. The counterattacker uses its reduced HP after taking damage.

## Movement And Targeting

`CellOverlay` should use unit move points from `TacticalUnitDef` instead of creature speed.

The initial implementation can keep uniform movement cost of 1 per passable battle cell, then route through `TerrainProfile` so terrain-specific movement costs can be introduced without changing callers.

Target overlays should distinguish:

- targets attackable from the current tile,
- targets attackable after moving,
- indirect targets attackable only without moving,
- empty reachable movement tiles.

Shooter-specific logic should be removed or mapped to AW direct/indirect weapon rules.

## Forecast And UI

`DamageForecast` should report HP damage rather than stack kills:

- expected initial damage,
- minimum and maximum damage when luck varies,
- defender HP after the strike,
- whether a counterattack is expected,
- expected counter damage,
- attacker HP after counterattack.

The current renderer can continue showing a compact tooltip/menu preview, but labels should avoid "kills" and use HP damage or remaining HP.

## Combat Request And Results

The current game still creates armies from `CreatureStack`. To keep this branch focused, add a boundary conversion from existing demo armies to tactical units. The compatibility mapping is fixed for this branch:

- Pikeman -> `LightInfantry`
- Archer -> `Catapult`
- Swordsman -> `Cavalry`
- Cavalier -> `HeavyCavalry`
- Goblin -> `LightInfantry`
- Wolf -> `Scout`

This keeps existing debug and encounter paths functional while the rest of the game is migrated later.

`CombatResult` can continue returning `Army` for now. Convert surviving tactical units back through the inverse compatibility mapping with one creature per living tactical unit. This preserves the existing screen transition contract while making battlefield combat use tactical units internally.

## Testing

Add a small Haxe test harness for the tactical combat model. The repository has no automated test framework, so the harness should be simple and buildable through a dedicated HXML file or a tiny test main.

Test cases:

- visual HP uses `ceil(internalHp / 10)`.
- full HP `Cavalry` attacking `LightInfantry` uses the source Tank-vs-Infantry primary damage table value.
- reduced HP `Cavalry` scales damage by visual HP.
- `LightInfantry` attacking `Cavalry` uses low machine gun damage.
- empty `Cavalry` primary ammo falls back to secondary damage when legal.
- terrain cover reduces damage based on defender visual HP.
- indirect attacks do not allow counterattacks.
- `Catapult` cannot move and attack in the same action.
- a surviving direct defender can counterattack when it has a legal weapon.

Verification commands:

- Run the focused test harness.
- Run `haxe build.hxml`.

## Rollout

Implement in small steps:

1. Add tactical data types and focused tests for pure damage behavior.
2. Replace `DamageModel` internals with tactical calculations or route it through `TacticalDamageModel`.
3. Adapt `BattleUnit` construction and compatibility mapping.
4. Update targeting and overlays for tactical range rules.
5. Update `DamageForecast` and renderer labels.
6. Build and manually exercise a combat encounter.

The branch should remain isolated as `aw-combat-system` until the broader model is playable and compile-clean.
