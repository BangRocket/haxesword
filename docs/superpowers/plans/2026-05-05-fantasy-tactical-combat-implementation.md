# Fantasy Tactical Combat Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace HoMM-style battlefield combat resolution with fantasy tactical unit roles that follow the Advance Wars combat mechanics spec.

**Architecture:** Add a tactical combat rules layer under `src/game/combat/`, then adapt `BattleUnit`, overlays, forecasts, AI, scene resolution, and renderer labels to consume it. Keep `CreatureStack` only at combat request/result boundaries.

**Tech Stack:** Haxe, HashLink target, existing `haxe build.hxml`, simple Haxe test main compiled through `test_tactical.hxml`.

---

### Task 1: Tactical Rules Layer

**Files:**
- Create: `src/game/combat/TacticalUnitType.hx`
- Create: `src/game/combat/TacticalMovementType.hx`
- Create: `src/game/combat/TacticalUnitDef.hx`
- Create: `src/game/combat/TacticalUnitDefs.hx`
- Create: `src/game/combat/TerrainProfile.hx`
- Create: `src/game/combat/WeaponProfile.hx`
- Create: `src/game/combat/WeaponTable.hx`
- Create: `src/game/combat/TacticalDamageModel.hx`
- Create: `test_tactical.hxml`
- Create: `test/TacticalDamageModelTest.hx`

- [ ] **Step 1: Write failing tests for visual HP, damage, ammo fallback, cover, and counterattack rules**

Run: `haxe test_tactical.hxml`
Expected: FAIL because `game.combat.TacticalDamageModel` does not exist.

- [ ] **Step 2: Add the tactical rules files**

Implement the unit role table, movement types, terrain cover, weapon profile selection, source damage matrix values needed by tests and current encounters, and deterministic damage calculations.

- [ ] **Step 3: Run tactical tests**

Run: `haxe test_tactical.hxml`
Expected: PASS.

### Task 2: Battle Unit And Scene Integration

**Files:**
- Modify: `src/game/combat/BattleUnit.hx`
- Modify: `src/game/combat/BattleScene.hx`
- Modify: `src/game/combat/DamageModel.hx`
- Modify: `src/game/combat/CombatResult.hx`

- [ ] **Step 1: Adapt `BattleUnit` to tactical fields**

Add `unitType`, `internalHp`, `ammo`, `provisions`, `visualHp`, and tactical display helpers while preserving grid identity fields.

- [ ] **Step 2: Replace strike resolution**

Route attacks through `TacticalDamageModel`, remove stack kill math from normal attacks, consume primary ammo, apply HP damage, remove destroyed units, and only counter when tactical rules allow it.

- [ ] **Step 3: Keep compatibility boundaries working**

Map existing `CreatureStack` entries to tactical unit roles during deployment and map surviving tactical units back to one `CreatureStack` each in `buildResult`.

### Task 3: Movement, Targeting, Forecast, AI, And Renderer

**Files:**
- Modify: `src/game/combat/CellOverlay.hx`
- Modify: `src/game/combat/DamageForecast.hx`
- Modify: `src/game/combat/BattleAI.hx`
- Modify: `src/game/render/BattleRenderer.hx`
- Modify: `src/game/combat/Initiative.hx`

- [ ] **Step 1: Update movement and targeting overlays**

Use tactical movement points, direct range, indirect range, and the no-move-then-attack rule for indirect units.

- [ ] **Step 2: Update damage forecast**

Forecast HP damage, HP remaining, and counterattack HP damage instead of kills.

- [ ] **Step 3: Update renderer and AI**

Render tactical role names/HP, update forecast text, and choose AI attacks by expected HP damage.

### Task 4: Verification

**Files:**
- Existing source and test files above.

- [ ] **Step 1: Run focused tests**

Run: `haxe test_tactical.hxml`
Expected: PASS.

- [ ] **Step 2: Run project build**

Run: `haxe build.hxml`
Expected: PASS.

- [ ] **Step 3: Commit implementation**

Commit message: `combat: implement fantasy tactical combat model`.
