import game.combat.TacticalDamageModel;
import game.combat.TacticalUnitType;
import game.combat.TerrainProfile;
import game.combat.BattleGrid;
import game.combat.BattleUnit;
import game.combat.CellOverlay;
import game.combat.Creature;
import game.combat.Side;

class TacticalDamageModelTest {
	static function main():Void {
		testVisualHpCeilsInternalHp();
		testCavalryPrimaryDamageAgainstLightInfantry();
		testReducedHpScalesByVisualHp();
		testLightInfantryBarelyDamagesCavalry();
		testPrimaryAmmoFallbackUsesSecondaryDamage();
		testCoverReducesDamageByDefenderVisualHp();
		testIndirectAttacksDoNotAllowCounter();
		testCatapultCannotMoveAndAttack();
		testCatapultCanAttackTargetAtRangeThreeFromCurrentTile();
		testCatapultShowsEmptyRangeCellsFromCurrentTile();
		testCavalryShowsMoveAndAttackArea();
		testCatapultDoesNotShowMoveAndAttackArea();
		testDirectSurvivorCanCounter();
		testDefendingStanceReducesDamage();
		testWoodsTerrainOutscoresPlainOnDefenderTile();
		testTreadsCostDoubleInWoods();
		testTiresCannotEnterMountain();
		testFootCanCrossMountainAtDoubleCost();
		testHeroAttackModBoostsDamage();
		testHeroDefenseModReducesDamage();
		testMountainBlocksIndirectLineOfSight();
		testStackSurvivorScalesWithHp();
		testAlliesAllowTransitButNotLanding();
		testSnowSlowsTreadsOnPlain();
		trace("TacticalDamageModelTest: PASS");
	}

	static function testVisualHpCeilsInternalHp():Void {
		assertEq(10, TacticalDamageModel.visualHp(100), "100 hp displays 10");
		assertEq(10, TacticalDamageModel.visualHp(91), "91 hp displays 10");
		assertEq(1, TacticalDamageModel.visualHp(1), "1 hp displays 1");
		assertEq(0, TacticalDamageModel.visualHp(0), "0 hp displays 0");
	}

	static function testCavalryPrimaryDamageAgainstLightInfantry():Void {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0
		});
		assertEq(75, damage, "Cavalry primary matches source Tank vs Infantry damage");
	}

	static function testReducedHpScalesByVisualHp():Void {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 55,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0
		});
		assertEq(45, damage, "6 visual HP scales 75 base damage to 45");
	}

	static function testLightInfantryBarelyDamagesCavalry():Void {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.LightInfantry,
			attackerHp: 100,
			attackerAmmo: 0,
			defenderType: TacticalUnitType.Cavalry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0
		});
		assertEq(5, damage, "LightInfantry uses low source Infantry vs Tank damage");
	}

	static function testPrimaryAmmoFallbackUsesSecondaryDamage():Void {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 0,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0
		});
		assertEq(70, damage, "Cavalry with no primary ammo falls back to secondary damage");
	}

	static function testCoverReducesDamageByDefenderVisualHp():Void {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: new TerrainProfile("City", 3),
			luck: 0
		});
		assertEq(45, damage, "3 cover at 10 visual HP subtracts 30 damage");
	}

	static function testIndirectAttacksDoNotAllowCounter():Void {
		assertFalse(TacticalDamageModel.canCounter(
			TacticalUnitType.Catapult,
			TacticalUnitType.Cavalry,
			3,
			false,
			100,
			9
		), "indirect attacks do not allow counters");
	}

	static function testCatapultCannotMoveAndAttack():Void {
		assertFalse(TacticalDamageModel.canAttackAfterMove(TacticalUnitType.Catapult), "Catapult cannot move and attack");
		assertTrue(TacticalDamageModel.canAttackAfterMove(TacticalUnitType.Cavalry), "Cavalry can move and attack");
	}

	static function testCatapultCanAttackTargetAtRangeThreeFromCurrentTile():Void {
		var grid = new BattleGrid();
		var archerCreature = new Creature(2, "Archer", 10, false, 2);
		var targetCreature = new Creature(3, "Goblin", 5, false, 1);
		var catapult = new BattleUnit(1, archerCreature, Side.Attacker, 1, 2, 2, 0);
		var target = new BattleUnit(2, targetCreature, Side.Defender, 1, 5, 2, 1);
		grid.placeUnit(catapult);
		grid.placeUnit(target);

		var overlay = CellOverlay.compute(catapult, grid);
		assertTrue(overlay.attackableFromHere[grid.cellIndex(5, 2)], "Catapult should attack a target at range 3");
		assertFalse(overlay.attackableFromMove[grid.cellIndex(5, 2)], "Catapult should not move-then-attack");
	}

	static function testCatapultShowsEmptyRangeCellsFromCurrentTile():Void {
		var grid = new BattleGrid();
		var archerCreature = new Creature(2, "Archer", 10, false, 2);
		var catapult = new BattleUnit(1, archerCreature, Side.Attacker, 1, 2, 2, 0);
		grid.placeUnit(catapult);

		var overlay = CellOverlay.compute(catapult, grid);
		assertTrue(overlay.attackRangeFromHere[grid.cellIndex(5, 2)], "Catapult should show empty range-3 cells");
		assertFalse(overlay.attackRangeFromHere[grid.cellIndex(3, 2)], "Catapult should not show adjacent minimum-range blind spot");
	}

	static function testCavalryShowsMoveAndAttackArea():Void {
		var grid = new BattleGrid();
		var swordsmanCreature = new Creature(5, "Swordsman", 35, false, 3);
		var cavalry = new BattleUnit(1, swordsmanCreature, Side.Attacker, 1, 2, 2, 0);
		grid.placeUnit(cavalry);

		var overlay = CellOverlay.compute(cavalry, grid);
		assertTrue(overlay.attackRangeAfterMove[grid.cellIndex(8, 3)], "Cavalry should threaten cells one step beyond its move range");
		assertTrue(overlay.reachable[grid.cellIndex(8, 2)], "Cavalry should still show movement range");
		assertTrue(overlay.attackRangeFromHere[grid.cellIndex(3, 2)], "Cavalry should still show current attack range");
	}

	static function testCatapultDoesNotShowMoveAndAttackArea():Void {
		var grid = new BattleGrid();
		var archerCreature = new Creature(2, "Archer", 10, false, 2);
		var catapult = new BattleUnit(1, archerCreature, Side.Attacker, 1, 2, 2, 0);
		grid.placeUnit(catapult);

		var overlay = CellOverlay.compute(catapult, grid);
		assertFalse(overlay.attackRangeAfterMove[grid.cellIndex(8, 2)], "Catapult should not show move-and-attack area");
	}

	static function testTreadsCostDoubleInWoods():Void {
		var grid = new BattleGrid();
		var swordsman = new Creature(5, "Swordsman", 35, false, 3);
		var cavalry = new BattleUnit(1, swordsman, Side.Attacker, 1, 5, 5, 0);
		grid.placeUnit(cavalry);
		grid.setTerrain(5, 4, TerrainProfile.woods());

		var overlay = CellOverlay.compute(cavalry, grid);
		assertEq(2, overlay.moveCost[grid.cellIndex(5, 4)], "Treads pay 2 movement to enter woods");
	}

	static function testTiresCannotEnterMountain():Void {
		var grid = new BattleGrid();
		var wolf = new Creature(4, "Wolf", 20, false, 2);
		var scout = new BattleUnit(1, wolf, Side.Attacker, 1, 5, 5, 0);
		grid.placeUnit(scout);
		grid.setTerrain(6, 5, TerrainProfile.mountain());

		var overlay = CellOverlay.compute(scout, grid);
		assertFalse(overlay.reachable[grid.cellIndex(6, 5)], "Tires cannot enter mountain tiles");
	}

	static function testFootCanCrossMountainAtDoubleCost():Void {
		var grid = new BattleGrid();
		var pikeman = new Creature(1, "Pikeman", 10, false, 1);
		var infantry = new BattleUnit(1, pikeman, Side.Attacker, 1, 5, 5, 0);
		grid.placeUnit(infantry);
		grid.setTerrain(6, 5, TerrainProfile.mountain());

		var overlay = CellOverlay.compute(infantry, grid);
		assertTrue(overlay.reachable[grid.cellIndex(6, 5)], "Foot can step onto a mountain");
		assertEq(2, overlay.moveCost[grid.cellIndex(6, 5)], "Foot pays 2 movement to enter mountain");
	}

	static function testStackSurvivorScalesWithHp():Void {
		var pikeman = new Creature(1, "Pikeman", 10, false, 1);
		var unit = new BattleUnit(1, pikeman, Side.Attacker, 8, 0, 0, 0);
		unit.applyHpDamage(70); // 100 -> 30
		assertEq(3, unit.survivorCount(), "stack of 8 at 30HP returns 3 survivors");
		unit.applyHpDamage(29); // 30 -> 1
		assertEq(1, unit.survivorCount(), "stack of 8 at 1HP still has 1 survivor");
		unit.applyHpDamage(1);  // 1 -> 0
		assertEq(0, unit.survivorCount(), "dead stack returns 0");
	}

	static function testAlliesAllowTransitButNotLanding():Void {
		var grid = new BattleGrid();
		var swordsman = new Creature(5, "Swordsman", 35, false, 3);
		var ally = new BattleUnit(1, swordsman, Side.Attacker, 1, 5, 5, 0);
		var moving = new BattleUnit(2, swordsman, Side.Attacker, 1, 4, 5, 0);
		grid.placeUnit(ally);
		grid.placeUnit(moving);

		var overlay = CellOverlay.compute(moving, grid);
		assertFalse(overlay.reachable[grid.cellIndex(5, 5)], "cannot land on an allied tile");
		// (6,5) is reachable only if we transit through (5,5) where the ally stands.
		assertTrue(overlay.reachable[grid.cellIndex(6, 5)], "can pass through allied unit to land beyond");
	}

	static function testSnowSlowsTreadsOnPlain():Void {
		var grid = new BattleGrid();
		grid.weather = Snow;
		var swordsman = new Creature(5, "Swordsman", 35, false, 3);
		var cavalry = new BattleUnit(1, swordsman, Side.Attacker, 1, 5, 5, 0);
		grid.placeUnit(cavalry);

		var overlay = CellOverlay.compute(cavalry, grid);
		assertEq(2, overlay.moveCost[grid.cellIndex(5, 4)], "snow doubles treads cost on plain (1+1=2)");
	}

	static function testMountainBlocksIndirectLineOfSight():Void {
		var grid = new BattleGrid();
		var archer = new Creature(2, "Archer", 10, false, 2);
		var goblin = new Creature(3, "Goblin", 5, false, 1);
		var catapult = new BattleUnit(1, archer, Side.Attacker, 1, 2, 2, 0);
		var target = new BattleUnit(2, goblin, Side.Defender, 1, 5, 2, 1);
		grid.placeUnit(catapult);
		grid.placeUnit(target);
		// Plant a mountain on the straight line between (2,2) and (5,2).
		grid.setTerrain(3, 2, TerrainProfile.mountain());

		var overlay = CellOverlay.compute(catapult, grid);
		assertFalse(overlay.attackableFromHere[grid.cellIndex(5, 2)],
			"Catapult should not be able to fire through a mountain");
	}

	static function testHeroAttackModBoostsDamage():Void {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0,
			attackerAtkMod: 120
		});
		assertEq(90, damage, "Cavalry vs LightInfantry baseline 75 scales to 90 at +20% atk");
	}

	static function testHeroDefenseModReducesDamage():Void {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0,
			defenderDefMod: 125
		});
		assertEq(60, damage, "75 raw / 1.25 def-mod = 60");
	}

	static function testWoodsTerrainOutscoresPlainOnDefenderTile():Void {
		var onPlain = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.plain(),
			luck: 0
		});
		var inWoods = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.woods(),
			luck: 0
		});
		assertEq(onPlain - 10, inWoods, "woods (cover 2) shaves 10 more damage than plain (cover 1) at 10 visual HP");
	}

	static function testDefendingStanceReducesDamage():Void {
		var baseline = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0
		});
		var defended = TacticalDamageModel.calculateDamage({
			attackerType: TacticalUnitType.Cavalry,
			attackerHp: 100,
			attackerAmmo: 9,
			defenderType: TacticalUnitType.LightInfantry,
			defenderHp: 100,
			terrain: TerrainProfile.road(),
			luck: 0,
			defenderDefending: true
		});
		assertEq(baseline - 10, defended, "defending grants +1 cover (10 dmg less at 10 visual HP)");
	}

	static function testDirectSurvivorCanCounter():Void {
		assertTrue(TacticalDamageModel.canCounter(
			TacticalUnitType.Cavalry,
			TacticalUnitType.LightInfantry,
			1,
			true,
			25,
			0
		), "surviving adjacent direct defender can counter with legal weapon");
	}

	static function assertEq(expected:Int, actual:Int, label:String):Void {
		if (expected != actual) {
			throw '$label: expected $expected, got $actual';
		}
	}

	static function assertTrue(value:Bool, label:String):Void {
		if (!value) throw label;
	}

	static function assertFalse(value:Bool, label:String):Void {
		if (value) throw label;
	}
}
