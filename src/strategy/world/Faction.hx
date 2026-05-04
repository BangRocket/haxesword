package strategy.world;

import strategy.army.Creature;
import strategy.army.Creatures;
import strategy.core.Resources;

typedef DwellingDef = {
	var creature:Creature;
	var weeklyGrowth:Int;
	var buildCost:Resources;
	var creatureCost:Resources;
};

/**
 * Phase 13 has a single hardcoded faction (Castle). Phase 17+ moves
 * faction config into JSON.
 */
class Faction {
	public static inline var CASTLE = 0;

	static var castleDwellings:Array<DwellingDef> = null;

	public static function dwellings(faction:Int):Array<DwellingDef> {
		if (castleDwellings == null) buildCastle();
		return castleDwellings;
	}

	public static function name(faction:Int):String return "Castle";

	static function buildCastle():Void {
		castleDwellings = [
			{ creature: Creatures.PIKEMAN,
			  weeklyGrowth: 14,
			  buildCost:    new Resources({gold: 100,  wood: 5}),
			  creatureCost: new Resources({gold: 60}) },
			{ creature: Creatures.ARCHER,
			  weeklyGrowth: 9,
			  buildCost:    new Resources({gold: 200,  wood: 5}),
			  creatureCost: new Resources({gold: 100}) },
			{ creature: Creatures.SWORDSMAN,
			  weeklyGrowth: 5,
			  buildCost:    new Resources({gold: 800,  wood: 5,  ore: 5}),
			  creatureCost: new Resources({gold: 250}) },
			{ creature: Creatures.CAVALIER,
			  weeklyGrowth: 1,
			  buildCost:    new Resources({gold: 2000, wood: 10, ore: 10}),
			  creatureCost: new Resources({gold: 1000}) },
		];
	}
}
