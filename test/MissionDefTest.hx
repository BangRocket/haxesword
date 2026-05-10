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
