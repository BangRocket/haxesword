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
