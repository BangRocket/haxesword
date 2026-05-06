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
		var archerCreature = new Creature(2, "Archer", 6, 3, 2, 3, 10, 4, true, 12, false, 2);
		var targetCreature = new Creature(3, "Goblin", 4, 2, 1, 2, 5, 5, false, 0, false, 1);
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
		var archerCreature = new Creature(2, "Archer", 6, 3, 2, 3, 10, 4, true, 12, false, 2);
		var catapult = new BattleUnit(1, archerCreature, Side.Attacker, 1, 2, 2, 0);
		grid.placeUnit(catapult);

		var overlay = CellOverlay.compute(catapult, grid);
		assertTrue(overlay.attackRangeFromHere[grid.cellIndex(5, 2)], "Catapult should show empty range-3 cells");
		assertFalse(overlay.attackRangeFromHere[grid.cellIndex(3, 2)], "Catapult should not show adjacent minimum-range blind spot");
	}

	static function testCavalryShowsMoveAndAttackArea():Void {
		var grid = new BattleGrid();
		var swordsmanCreature = new Creature(5, "Swordsman", 10, 10, 6, 9, 35, 5, false, 0, false, 3);
		var cavalry = new BattleUnit(1, swordsmanCreature, Side.Attacker, 1, 2, 2, 0);
		grid.placeUnit(cavalry);

		var overlay = CellOverlay.compute(cavalry, grid);
		assertTrue(overlay.attackRangeAfterMove[grid.cellIndex(8, 3)], "Cavalry should threaten cells one step beyond its move range");
		assertTrue(overlay.reachable[grid.cellIndex(8, 2)], "Cavalry should still show movement range");
		assertTrue(overlay.attackRangeFromHere[grid.cellIndex(3, 2)], "Cavalry should still show current attack range");
	}

	static function testCatapultDoesNotShowMoveAndAttackArea():Void {
		var grid = new BattleGrid();
		var archerCreature = new Creature(2, "Archer", 6, 3, 2, 3, 10, 4, true, 12, false, 2);
		var catapult = new BattleUnit(1, archerCreature, Side.Attacker, 1, 2, 2, 0);
		grid.placeUnit(catapult);

		var overlay = CellOverlay.compute(catapult, grid);
		assertFalse(overlay.attackRangeAfterMove[grid.cellIndex(8, 2)], "Catapult should not show move-and-attack area");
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
