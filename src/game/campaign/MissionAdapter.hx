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
