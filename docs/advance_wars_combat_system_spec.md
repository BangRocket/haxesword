# Advance Wars (GBA) Combat System Technical Specification

## Document Purpose

This document provides a complete, generic technical specification of the combat system from Advance Wars for the Game Boy Advance, derived from analysis of the full decompilation at https://github.com/ketsuban/advancewars. The specification is written in engine-agnostic terms to enable faithful recreation in any game engine. All proprietary names are preserved for clarity, but concepts are described generically.

---

## 1. Core Architecture Overview

### 1.1 Memory Layout (from linker.ld)

The game uses a standard GBA memory map:
- **EWRAM** (0x02000000, 256KB): Primary working RAM for game state, unit arrays, map data
- **IWRAM** (0x03000000, 32KB): Fast scratch RAM for interrupt handlers and critical structures
- **ROM** (0x08000000, 32MB max): Game code and static data tables

### 1.2 Key Data Structures (from assembly analysis)

**Unit Array**: Located at EWRAM address `gUnknown_03000E10`:
- Array of **40 slots** maximum (0x28 units)
- Each unit is **96 bytes** (0x60) structured as follows:
  - Offset 0x00: Unit Type ID (u8) - see Section 2
  - Offset 0x01-0x03: Status flags and owner data
  - Offset 0x04-0x05: Position coordinates (x, y)
  - Offset 0x06-0x07: HP (stored as 0-100 internally, displayed as 1-10)
  - Offset 0x08-0x09: Ammo
  - Offset 0x0A-0x0B: Fuel
  - Offset 0x0C: Movement Type
  - Offset 0x0D-0x0F: Vision, Range
  - Offset 0x10-0x11: Capture progress
  - Offset 0x12: Unit state flags (bit 0 = active, bit 1 = moved, bit 2 = done)
  - Offset 0x13-0x5F: Additional status, CO modifiers, terrain data

**Terrain Map**: A separate 2D array storing terrain type IDs for each map tile.

**Commander State**: Array of 24-byte structures at `gUnknown_03001D50` storing CO power charge for each player.

---

## 2. Unit System

### 2.1 Complete Unit Roster (18 Types)

Advance Wars GBA contains 18 distinct unit types, each with unique stats. All units share the same internal HP pool (100 points, displayed as 10).

| ID | Unit Name | Cost | Move | Vision | Move Type | Fuel | Fuel/Day | Ammo | Range | Primary Weapon | Secondary Weapon |
|----|-----------|------|------|--------|-----------|------|----------|------|-------|----------------|------------------|
| 0 | Infantry | 1000 | 3 | 2 | Foot | 99 | 0 | - | 1 | - | Machine Gun |
| 1 | Mech | 3000 | 2 | 2 | Boot | 70 | 0 | 3 | 1 | Bazooka | Machine Gun |
| 2 | Recon | 4000 | 8 | 5 | Tires | 80 | 0 | - | 1 | - | Machine Gun |
| 3 | Tank | 7000 | 6 | 3 | Treads | 70 | 0 | 9 | 1 | Cannon | Machine Gun |
| 4 | Medium Tank | 16000 | 5 | 1 | Treads | 50 | 0 | 8 | 1 | Cannon | Machine Gun |
| 5 | Artillery | 6000 | 5 | 1 | Treads | 50 | 0 | 9 | 2-3 | Cannon | - |
| 6 | Rocket | 15000 | 5 | 1 | Tires | 50 | 0 | 6 | 3-5 | Rockets | - |
| 7 | Anti-Air | 8000 | 6 | 2 | Treads | 60 | 0 | 9 | 1 | Vulcan Cannon | - |
| 8 | Missile | 12000 | 4 | 5 | Tires | 50 | 0 | 6 | 3-5 | SAM Missiles | - |
| 9 | Battle Copter | 9000 | 6 | 3 | Air | 99 | 2 | 6 | 1 | Air-to-Surface | Machine Gun |
| 10 | Transport Copter | 5000 | 6 | 2 | Air | 99 | 2 | - | - | - | - |
| 11 | Fighter | 20000 | 9 | 2 | Air | 99 | 5 | 9 | 1 | Air-to-Air Missiles | - |
| 12 | Bomber | 22000 | 7 | 2 | Air | 99 | 5 | 9 | 1 | Bombs | - |
| 13 | Lander | 12000 | 6 | 1 | Lander | 99 | 1 | - | - | - | - |
| 14 | Cruiser | 18000 | 6 | 3 | Sea | 99 | 1 | 9 | 1 | Anti-Ship Missiles | Anti-Air Guns |
| 15 | Submarine | 20000 | 5 | 5 | Sea | 60 | 1/5* | 6 | 1 | Torpedoes | - |
| 16 | Battleship | 28000 | 5 | 2 | Sea | 99 | 1 | 9 | 2-6 | Cannons | - |
| 17 | APC | 5000 | 6 | 1 | Treads | 60 | 0 | - | - | - | - |

*Submarine fuel consumption is 1 per day when surfaced, 5 per day when dived.

### 2.2 Unit Categories (Meta-Concept)

Units are organized into implicit categories that affect CO bonuses, terrain interactions, and weapon matchups:

- **Foot Soldiers**: Infantry, Mech (can capture, enhanced mountain vision)
- **Direct Combat**: Recon, Tank, Medium Tank, Anti-Air, Battle Copter, Fighter, Bomber, Cruiser, Submarine (must be adjacent to target)
- **Indirect Combat**: Artillery, Rocket, Missile, Battleship (attack at range, cannot counterattack)
- **Transport**: Transport Copter, Lander, APC (carry other units)
- **Air Units**: Battle Copter, Transport Copter, Fighter, Bomber (ignore terrain)
- **Naval Units**: Lander, Cruiser, Submarine, Battleship (sea-only movement)
- **Vehicles**: Recon, Tank, Medium Tank, Artillery, Rocket, Anti-Air, Missile, APC (treads/tires)

### 2.3 Transport System

| Transport | Capacity | Restrictions |
|-----------|----------|--------------|
| APC | 1 | Foot soldiers only |
| Transport Copter | 1 | Foot soldiers only |
| Lander | 2 | Any ground units (4 if carrying loaded APCs) |

Loading and unloading consumes the transported unit's turn but not the transport's. Units cannot attack or capture on the same turn they are dropped.

---

## 3. Terrain System

### 3.1 Terrain Types

The battlefield consists of a tile grid. Each terrain type has:
- **Defense Stars** (0-5): Contributes to defender's damage reduction
- **Movement Costs**: Per-movement-type cost to enter
- **Special Properties**

### 3.2 Complete Terrain Table

| Terrain | Def. Stars | Foot | Boot | Tires | Treads | Sea | Lander | Air | Hide FoW |
|---------|-----------|------|------|-------|--------|-----|--------|-----|----------|
| Road | 0 | 1 | 1 | 1 | 1 | N/A | N/A | 1 | No |
| Bridge | 0 | 1 | 1 | 1 | 1 | N/A | N/A | 1 | No |
| River | 0 | 2 | 1 | N/A | N/A | N/A | N/A | 1 | No |
| Plain | 1 | 1 | 1 | 2 | 1 | N/A | N/A | 1 | No |
| Wood | 2 | 1 | 1 | 3 | 2 | N/A | N/A | 1 | **Yes** |
| Mountain | 4 | 2 | 1 | N/A | N/A | N/A | N/A | 1 | No |
| City | 3 | 1 | 1 | 1 | 1 | N/A | N/A | 1 | No* |
| Factory | 3 | 1 | 1 | 1 | 1 | N/A | N/A | 1 | No |
| Airport | 3 | 1 | 1 | 1 | 1 | N/A | N/A | 1 | No |
| Port | 3 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | No |
| HQ | 4 | 1 | 1 | 1 | 1 | N/A | N/A | 1 | No |
| Missile Silo | 3 | 1 | 1 | 1 | 1 | N/A | N/A | 1 | No |
| Sea | 0 | N/A | N/A | N/A | N/A | 1 | 1 | 1 | No |
| Shoal | 0 | 1 | 1 | 1 | 1 | N/A | 1 | 1 | No |
| Reef | 1 | N/A | N/A | N/A | N/A | 2 | 2 | 1 | **Yes** |
| Pipe | 0 | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A |

*In Days of Ruin only; GBA version does not hide units on properties.

### 3.3 Terrain Special Properties

- **Woods/Reefs**: In Fog of War, enemy units inside are hidden unless an allied unit is directly adjacent.
- **Mountains**: Infantry and Mechs gain +3 vision when stationed on mountains (total 5 vision).
- **Properties** (City, Factory, Airport, Port, HQ): Generate 1000 funds per turn for the owning player. Can repair and resupply friendly units. Allow unit production (see Section 9).
- **Capturing**: Foot soldiers can capture enemy/neutral properties. Each HP point contributes 1 capture point per turn. Properties require 20 capture points (displayed as 20). At 10 visual HP, a foot soldier captures in 2 turns. Sami captures at 1.5x speed (requires 14 points, effectively 2 turns at full HP with 13 remainder).

---

## 4. Damage System

### 4.1 Base Damage Table

The following matrix defines the base damage percentage for every attacker-defender matchup **before any modifiers**. A dash (-) indicates the attacker cannot target that defender. Values in parentheses are secondary weapon (machine gun) damage where applicable.

| Attacker \ Defender | Infantry | Mech | Recon | Tank | Med Tank | Artillery | Rocket | Anti-Air | Missile | B-Copter | T-Copter | Fighter | Bomber | Lander | Cruiser | Submarine | Battleship |
|---------------------|----------|------|-------|------|----------|-----------|--------|----------|---------|----------|----------|---------|--------|--------|---------|-----------|------------|
| **Infantry** (MG) | 55 | 45 | 12 | 5 | 1 | 14 | 15 | 5 | 25 | 7 | 30 | - | - | - | - | - | - |
| **Mech** (Bazooka/MG) | 65/55 | 55/45 | 85/85 | 55/55 | 15/15 | 75/75 | 70/70 | 65/65 | 85/85 | -/- | -/- | - | - | - | - | - | - |
| **Recon** (MG) | 70 | 65 | 18 | 6 | 1 | 20 | 32 | 6 | 35 | 9 | 35 | - | - | - | - | - | - |
| **Tank** (Cannon/MG) | 75/70 | 65/55 | 35/6 | 55/6 | 15/1 | 45/45 | 45/45 | 5/5 | 55/55 | 10/10 | 40/35 | - | - | - | - | - | - |
| **Med Tank** (Cannon/MG) | 105/95 | 95/90 | 85/8 | 55/5 | 15/1 | 65/55 | 70/55 | 15/8 | 80/55 | 35/10 | 45/40 | - | - | - | - | - | - |
| **Artillery** | 90 | 85 | 80 | 70 | 45 | 75 | 80 | 75 | 85 | 65 | 95 | - | - | - | - | - | - |
| **Rocket** | 95 | 90 | 90 | 80 | 55 | 80 | 85 | 80 | 90 | 75 | 105 | - | - | - | - | - | - |
| **Anti-Air** | 105 | 95 | 45 | 8 | 1 | 50 | 55 | 7 | 55 | 12 | 45 | - | - | - | - | - | - |
| **Missile** | 95 | 90 | 55 | 25 | 10 | 65 | 75 | 35 | 65 | 65 | 95 | - | - | - | - | - | - |
| **B-Copter** (ATS/MG) | 75/35 | 70/35 | 55/20 | 55/10 | 25/1 | 65/25 | 60/30 | 25/10 | 65/10 | -/- | -/- | - | - | - | - | - | - |
| **T-Copter** | - | - | - | - | - | - | - | - | - | - | - | - | - | - | - | - | - |
| **Fighter** | - | - | - | - | - | - | - | - | - | 100 | 100 | 55 | 65 | - | - | - | - |
| **Bomber** | - | - | - | - | - | - | - | - | - | 120 | 120 | 100 | 100 | 95 | 85 | - | 75 |
| **Cruiser** (ASM/AAG) | - | - | - | - | - | - | - | - | - | 115/115 | 115/115 | 55/55 | 65/65 | 25/25 | 25/25 | 90/90 | 55/95 |
| **Submarine** | - | - | - | - | - | - | - | - | - | - | - | - | - | 95 | 95 | 55 | 50 |
| **Battleship** | 95 | 90 | 90 | 80 | 55 | 85 | 85 | 85 | 95 | - | - | - | - | 95 | 95 | 95 | 50 |

**Key Notes:**
- T-Copter cannot attack any unit.
- Primary weapons require ammo; secondary machine guns require no ammo.
- If primary weapon ammo is 0, the unit uses its secondary weapon (if available) at reduced damage.
- Indirect units (Artillery, Rocket, Missile, Battleship) cannot counterattack.
- Fighters only attack air units. Bombers attack ground and sea but not air.

### 4.2 Damage Calculation Formula

The final damage percentage is computed in stages:

```
STAGE 1: Base Damage Lookup
  base = damage_table[attacker_type][defender_type]
  If attacker has no ammo for primary weapon and has secondary:
    base = secondary_weapon_damage

STAGE 2: Attacker Scaling
  scaled = base * (attacker_HP / 10)
  Where attacker_HP is visual HP (1-10), internally stored as 10-100

STAGE 3: CO Attack Modifier
  atk_modified = scaled * (attacker_CO_atk / 100)
  Default CO attack = 100

STAGE 4: Luck Addition
  luck_damage = random(0, max_luck)
  atk_with_luck = atk_modified + luck_damage
  Standard luck range: 0-9 (Nell: 0-19 daily, 0-60 under power; Sonja: -15 to 9)

STAGE 5: Defender CO Defense Modifier
  def_modified = atk_with_luck * (100 / defender_CO_def)
  Default CO defense = 100

STAGE 6: Terrain Defense Reduction
  terrain_def = terrain_stars * defender_HP * 0.1
  (1% per star per visual HP point)
  final = def_modified - terrain_def

STAGE 7: Floor and Round
  final = floor(max(0, final))
```

**Critical Formula Property**: Defense modifiers apply to the *total* damage (including luck), making defense exponentially more powerful than equivalent attack bonuses. A unit reaching 100% effective defense becomes completely invulnerable to combat damage.

### 4.3 Counterattacks

Direct-fire units can counterattack when attacked if:
1. The attack was direct (indirect attacks cannot be countered)
2. The defender survives the initial attack
3. The defender's weapon can target the attacker

Counterattack damage uses the same formula with:
- Attacker and defender swapped
- Defender uses their reduced HP from after the initial attack

**Exception**: Sonja's Super CO Power (Counter Break) reverses the order - defenders strike first during counterattacks.

### 4.4 HP Display Quirk (Meta-Concept)

Internally, units store HP as 1-100. The displayed HP (1-10) is `ceil(internal_HP / 10)`. This means:
- A unit showing 10 HP could be anywhere from 91-100 internal
- A unit showing 1 HP could be 1-10 internal
- Damage calculations use the **visual** HP for scaling (1-10), not the precise internal value
- Two units both showing 10 HP deal identical damage and receive identical terrain defense, even if one is at 91 and the other at 100 internally

### 4.5 Destruction Rules

- When a unit's internal HP reaches 0, it is destroyed and removed from play
- Only direct combat can reduce HP to 0
- CO Powers that deal damage (meteors, missiles, tsunami) floor at 1 HP minimum and cannot destroy units directly
- Black Bomb (not in AW1) inflicts fixed 5 HP damage ignoring all formulas

---

## 5. Commander (CO) System

### 5.1 AW1 CO Roster (11 Playable + 1 Enemy-Only)

| CO | Faction | D2D Attack | D2D Defense | Special Ability | CO Power | Bars | Power Effect |
|----|---------|------------|-------------|-----------------|----------|------|--------------|
| **Andy** | Orange Star | 100% | 100% | None | Hyper Repair | 3 | All units +2 HP, +10% ATK/DEF |
| **Max** | Orange Star | 150% Direct, 90% Indirect | 100% | Direct units +50% ATK, Indirect -10% ATK & -1 range | Max Force | 3 | Direct non-foot +35% ATK, +10% DEF, +1 move; Others +10% ATK/DEF |
| **Sami** | Orange Star | 120% Foot, 90% Direct | 100% | Foot soldiers 1.5x capture speed, Transports +1 move | Double Time | 3 | Foot +1 move, +35% ATK, +15% DEF, terrain cost=1; Others +10% ATK/DEF |
| **Nell** | Orange Star | 100% | 100% | Luck 0-19 (vs standard 0-9) | Lucky Star | 3 | Luck 0-59, +10% ATK/DEF |
| **Olaf** | Blue Moon | 100% | 100% | Immune to snow movement; Rain affects him like snow | Blizzard | 3 | Snow weather for 1 turn, +10% DEF |
| **Grit** | Blue Moon | 80% Direct, 120% Indirect | 100% | Indirect +20% ATK, +1 range | Snipe Attack | 3 | Indirect +2 range, +65% ATK, +10% DEF; Others +10% ATK/DEF |
| **Eagle** | Green Earth | 115% Air, 70% Naval | 110% Air | Air units -2 fuel/day | Lightning Strike | 5 | Non-foot units can move again after acting; All units -20% ATK/DEF for turn |
| **Drake** | Green Earth | 80% Air, 100% Naval | 110% Naval | Immune to rain movement penalty | Tsunami | 4 | All enemy units -1 HP, +10% ATK/DEF |
| **Kanbei** | Yellow Comet | 130% | 130% | All units +20% cost | Morale Boost | 5 | +20% ATK, +10% DEF |
| **Sonja** | Yellow Comet | 100% | 100% | Luck -15 to 9; +1 vision in FoW; HP hidden from enemies | Enhanced Vision | 3 | +2 vision, see into woods/reefs, +10% ATK/DEF |
| **Sturm** | Black Hole | 80% (Player) / 120% (Campaign AI) | 120% (Player) / 80% (Campaign AI) | Movement cost = 1 on all terrain (except snow) | Meteor Strike | 5 | 4 HP (Player) / 8 HP (Campaign) meteor, +20% ATK, +30% DEF |

### 5.2 CO Power Charge System

CO Powers charge based on **economic value of damage dealt and received**:
- The CO Power bar has segments (stars/bars)
- Each bar requires approximately **9,000 value** of defensive charging (damage received)
- Offensive charging contributes at 1/4 the rate in AW1 (damage dealt)
- Each use increases cost by 20%, capping at 280% for the 10th use, then stabilizing at 200%
- When a CO Power is activated, charging is frozen until the player's next turn

### 5.3 Standard CO Power Boost (SCOPB)

All CO Powers in AW1 grant a universal **+10% ATK and +10% DEF** for the duration of the power. This is multiplicative with other modifiers (applied as 110/100 to the final stats).

---

## 6. Movement System

### 6.1 Movement Point Calculation

Movement follows these rules:
1. A unit has a base Movement stat (see Unit Roster)
2. Each terrain tile has a Movement Cost per movement type (see Terrain Table)
3. A unit can enter a tile if: `remaining_movement >= terrain_cost`
4. Movement cost is deducted, and the unit can continue to adjacent tiles
5. A unit CANNOT move through enemy units (they block paths)
6. A unit CAN move through allied units (they don't block, but can't end on same tile)

### 6.2 Movement Types

| Type | Applicable Units |
|------|-----------------|
| Foot | Infantry |
| Boot | Mech |
| Tires | Recon, Rocket, Missile |
| Treads | Tank, Medium Tank, Artillery, Anti-Air, APC |
| Sea | Cruiser, Submarine, Battleship |
| Lander | Lander |
| Air | All air units (all terrain cost = 1) |

### 6.3 Fuel System

- Each unit has a Fuel stat that depletes each turn
- **Ground units**: Fuel depletes only when moving (varies by terrain cost)
- **Air units**: Fuel depletes every turn regardless of movement (see Fuel/Day in roster)
- **Naval units**: Fuel depletes every turn regardless of movement
- A unit with 0 fuel cannot move but can still attack
- Air units with 0 fuel crash and are destroyed
- Fuel is restored to full when on a friendly Property (for applicable unit types) or when resupplied by an APC

### 6.4 Weather Movement Effects

**Clear**: Normal movement costs.

**Rain** (AW1):
- Tires movement on Plains: 2 -> 3
- Tires movement on Woods: 3 -> 4
- Treads movement on Plains: 1 -> 2
- Treads movement on Woods: 2 -> 3
- Fog of War vision reduced by 1 (minimum 1)
- Drake's units immune to rain movement penalty
- Olaf's units suffer snow-equivalent penalties in rain

**Snow** (AW1):
- Foot on Plains: 1 -> 2
- Foot on Mountains: 2 -> 4 (infantry cannot cross)
- Foot on Woods: 1 -> 2
- Boot on Mountains: 1 -> 2
- Tires on Plains: 2 -> 3
- Tires on Woods: 3 -> 4
- Treads on Plains: 1 -> 2
- Treads on Woods: 2 -> 3
- Air on ALL terrain: 1 -> 2
- Sea/Lander on Sea: 1 -> 2
- Olaf's units completely immune
- Sturm's movement cost = 1 advantage disabled in snow

---

## 7. Fog of War System

### 7.1 Core Mechanics

When enabled, Fog of War obscures the battlefield:
- Each unit reveals tiles in a radius equal to its Vision stat
- Enemy units outside vision range are invisible and cannot be targeted
- Allied vision is shared (including across allied teams)
- Owned properties provide vision of units on them

### 7.2 Hidden Units

- **Woods**: Hide ground units unless adjacent allied unit present
- **Reefs**: Hide sea units unless adjacent allied unit present
- Submarines when dived are always hidden unless adjacent

### 7.3 Ambush Mechanic

When a unit attempts to move into or through a tile containing a hidden enemy:
- The moving unit is immediately halted at the first contact point
- The unit's movement ends for the turn
- The unit cannot take any other action (attack, capture, etc.)
- The hidden enemy is revealed

### 7.4 Vision Modifiers

- Infantry/Mech on Mountains: Vision +3 (total 5)
- Sonja: All units +1 vision
- Sonja's CO Power: Can see into Woods/Reefs without adjacency
- Rain: All vision -1 (minimum 1)
- Recon unit: Exceptional 5 vision range

### 7.5 AI Behavior in Fog (Meta-Concept)

The GBA AI has imperfect Fog of War handling:
- The AI can see the entire map EXCEPT for Woods and Reefs
- The AI ignores hidden units in Woods/Reefs unless it accidentally sights them
- The AI CAN be ambushed (its movement is halted by hidden units)
- The AI will not deliberately target units it should not be able to see

---

## 8. Economy and Production System

### 8.1 Income

- Each property owned by a player generates **1000 funds per turn**
- Income is collected at the start of each turn
- Properties include: Cities, Factories, Airports, Ports, HQs

### 8.2 Unit Production

| Building | Producible Units |
|----------|-----------------|
| **Factory** | Infantry, Mech, Recon, Tank, Medium Tank, Artillery, Rocket, Anti-Air, Missile, APC |
| **Airport** | Transport Copter, Battle Copter, Fighter, Bomber |
| **Port** | Lander, Cruiser, Submarine, Battleship |

Production rules:
- One unit per building per turn
- New unit appears on the building tile
- Cannot produce if an existing unit (any team) occupies the tile
- Unit cost is deducted immediately
- Kanbei's units cost +20%

### 8.3 Repair and Resupply

Friendly units on friendly properties can:
- **Repair**: Restore 2 HP per turn, cost = 10% of unit base cost per HP
- **Resupply**: Restore ammo and fuel to maximum (free)
- Repair stops when unit reaches 10 visual HP (100 internal)

APC can resupply adjacent units (fuel and ammo) for free but cannot repair HP.

---

## 9. Turn Structure and Meta Mechanics

### 9.1 Turn Order

1. **Income Phase**: Collect funds from all owned properties
2. **CO Power Charge**: Calculate charge from previous turn's damage
3. **Unit Command Phase**: Player commands each unit (move, attack, capture, etc.)
4. **Building Phase**: Build new units from factories/airports/ports
5. **End Turn**: Pass to next player

### 9.2 Game Modes

- **Campaign**: Story mode with progression, CO selection on some maps
- **War Room**: Challenge maps with scoring (Speed, Power, Technique)
- **Versus**: Custom matches with 2-4 players
- **Design Maps**: Map editor for custom battlefields

### 9.3 Scoring System (Campaign/War Room)

- **Speed**: Based on days taken to complete (faster = better)
- **Power**: Based on enemy units destroyed in a single day (maximize peak daily destruction)
- **Technique**: Based on units lost vs. units produced (keep losses low)
- Rank: S (best) > A > B > C

### 9.4 Victory Conditions

- **HQ Capture**: Capture the enemy Headquarters (instant win)
- **Annihilation**: Destroy all enemy units
- **Rout**: Enemy has no production facilities and no units

### 9.5 First Strike Advantage (Meta-Concept)

The player who moves first has a significant advantage on symmetric maps due to:
- First opportunity to capture neutral properties
- First opportunity to establish board control
- First opportunity to charge CO Power
- Many competitive maps and rules (AWBW) mitigate this with asymmetric starting positions or turn timers

---

## 10. Weather System

### 10.1 Random Weather

When enabled on a map:
- Each day, a random roll determines weather
- Base chance: ~4% for rain, 4% for snow (varies by player count)
- Weather lasts for exactly 1 day
- Drake presence: +7% rain chance per Drake
- Olaf: No natural snow bias in AW1

### 10.2 Weather-Causing CO Powers

| CO | Power | Weather Effect |
|----|-------|---------------|
| Olaf | Blizzard | Snow for 1 turn |
| Drake | Tsunami | Rain for 1 turn (AW1: rain only) |

---

## 11. Submarine Special Mechanics

### 11.1 Dive/Surface States

Submarines have two operational states:

**Surfaced**:
- Visible to all units normally
- Fuel consumption: 1/day
- Can be attacked by any naval or air unit

**Dived**:
- Hidden from enemies (except when adjacent to Cruiser or in vision+adjacency)
- Fuel consumption: 5/day
- Can only be attacked by Cruisers
- Cruisers have 100% base damage against dived subs (via Anti-Ship Missiles)
- Submarines cannot attack while dived (must surface first, but see below)

### 11.2 Sub Attack Rules

In AW1, submarines must **surface to attack**. The attack sequence:
1. Sub surfaces (consumes dive status)
2. Sub attacks target
3. Sub remains surfaced after attack

This is a critical vulnerability - the submarine is exposed to counterattack from any naval/air unit after attacking.

---

## 12. Indirect Combat Rules

### 12.1 Ranged Attack Mechanics

Indirect units (Artillery, Rocket, Missile, Battleship) have minimum and maximum range:
- **Artillery**: Range 2-3 (cannot attack adjacent)
- **Rocket**: Range 3-5
- **Missile**: Range 3-5
- **Battleship**: Range 2-6

Indirect units:
- CANNOT move and attack on the same turn
- CANNOT counterattack when attacked
- MUST have line of sight to target (not blocked by terrain or units)
- Are vulnerable to direct attacks without retaliation

### 12.2 Grit's Range Extension

Grit's CO Power grants +2 range to indirect units:
- Artillery: 2-3 -> 2-5
- Rocket: 3-5 -> 3-7
- Missile: 3-5 -> 3-7
- Battleship: 2-6 -> 2-8

---

## 13. Implementation Notes for Engine Recreation

### 13.1 Data Structures

```
Unit {
    u8 type_id;           // 0-17
    u8 owner;             // 0-3 (player index)
    u8 x, y;              // map coordinates
    u8 internal_hp;       // 0-100
    u8 visual_hp;         // ceil(internal_hp / 10), 1-10
    u8 ammo;              // current ammo
    u8 fuel;              // current fuel
    u8 moved_flag;        // 0 = can act, 1 = moved, 2 = done
    u8 dived;             // 0 = surfaced, 1 = dived (submarines)
    u8 carrying[2];       // unit IDs of transported units
    // ... additional state
}

TerrainTile {
    u8 type_id;           // terrain type
    u8 owner;             // property owner (if applicable)
    u8 defense_stars;     // 0-5
    u8 movement_cost[8];  // per movement type
    u8 hide_fow;          // boolean - hides units in FoW
}

CO {
    u8 id;
    s16 attack_mod[18];   // per-unit-type attack modifier (100 = baseline)
    s16 defense_mod[18];  // per-unit-type defense modifier
    s16 global_attack;    // universal attack modifier
    s16 global_defense;   // universal defense modifier
    u8 luck_min;          // minimum luck (usually 0)
    u8 luck_max;          // maximum luck (usually 9)
    // ... power definitions
}
```

### 13.2 Key Algorithms

**Damage Calculation Pseudocode:**
```
function calculate_damage(attacker, defender, terrain):
    base = BASE_DAMAGE_TABLE[attacker.type][defender.type]
    
    // Check ammo
    if attacker.ammo == 0 and has_secondary_weapon(attacker.type):
        base = SECONDARY_DAMAGE_TABLE[attacker.type][defender.type]
    
    // Stage 2: HP scaling
    scaled = base * (attacker.visual_hp / 10.0)
    
    // Stage 3: CO attack modifier
    atk_mod = get_co_attack_modifier(attacker.co, attacker.type)
    atk_modified = scaled * (atk_mod / 100.0)
    
    // Stage 4: Luck
    luck = random(attacker.co.luck_min, attacker.co.luck_max)
    atk_with_luck = atk_modified + luck
    
    // Stage 5: CO defense modifier  
    def_mod = get_co_defense_modifier(defender.co, defender.type)
    def_modified = atk_with_luck * (100.0 / def_mod)
    
    // Stage 6: Terrain defense
    terrain_stars = TERRAIN_DEFENSE[terrain.type]
    terrain_defense = terrain_stars * defender.visual_hp * 0.1
    final = def_modified - terrain_defense
    
    return floor(max(0, final))
```

**Movement Pathfinding:**
```
function get_movement_range(unit, map):
    costs = dijkstra_or_bfs(unit.x, unit.y, unit.movement_type, unit.movement_points)
    return all tiles where path_cost <= unit.movement_points
```

### 13.3 Constants Reference

- Max units per player: 50 (practical limit)
- Max map size: 30x20 tiles (AW1 standard)
- Max players: 4
- HP per visual point: 10 internal
- Capture requirement: 20 points
- Base income per property: 1000
- Repair rate: 2 HP per turn
- Repair cost: unit_cost * 0.1 per HP
- Standard luck range: 0-9
- Standard CO power boost: +10% ATK, +10% DEF

---

## 14. Summary of Meta-Concepts

1. **Information Asymmetry in FoW**: The AI can see through fog (except woods/reefs), creating a fundamentally different game against AI vs. human opponents.

2. **Defense Exponential Scaling**: Due to the damage formula structure, defense modifiers become exponentially more powerful as they stack, allowing invulnerability at 100%+ effective defense.

3. **HP Display vs. True HP**: The display rounding creates situations where a unit at 91 internal HP and a unit at 100 internal HP both show 10 HP but will perform identically in combat due to using visual HP.

4. **First Mover Advantage**: Symmetric maps heavily favor the first player, requiring asymmetric design or bidding systems for competitive play.

5. **CO Power Economy**: The charge system based on damage value means expensive units contribute more to charge, creating strategic tension between fielding elite units (more charge for/against) vs. spam (less charge).

6. **Terrain as Force Multiplier**: A unit on 4-star terrain at full HP effectively gains +40% defense, which is then multiplied by CO defense bonuses, making terrain positioning the core tactical element.

7. **Indirect Combat Triangle**: Artillery beats tanks at range, tanks beat artillery in direct combat, infantry/screens protect artillery from tanks.

8. **Fuel as Hidden Clock**: Air and naval units have daily fuel consumption independent of movement, creating a hidden time limit on their operational effectiveness.

---

*Document compiled from analysis of the Advance Wars GBA decompilation (https://github.com/ketsuban/advancewars) and cross-referenced with community documentation from Wars Wiki, Advance Wars Wiki, and Advance Wars By Web.*
