import game.combat.TacticalDamageModel;
import game.combat.TacticalUnitType;
import game.combat.TerrainProfile;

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
