package game.campaign;

import game.exploration.MapTile.TerrainType;

class MissionDef {
	public var id:String;
	public var displayName:String;
	public var briefing:String;
	public var mapWidth:Int;
	public var mapHeight:Int;
	public var terrain:Array<Array<TerrainKind>>;
	public var legacyTerrain:TerrainType;
	public var sides:Array<SideDef>;
	public var victory:VictoryCondition;
	public var economy:Null<EconomyConfig>;
	public var aiHint:AiPersonality;

	public function new(id:String, displayName:String, briefing:String,
	                    mapWidth:Int, mapHeight:Int,
	                    terrain:Array<Array<TerrainKind>>,
	                    legacyTerrain:TerrainType,
	                    sides:Array<SideDef>,
	                    victory:VictoryCondition,
	                    ?economy:EconomyConfig,
	                    aiHint:AiPersonality = Balanced) {
		this.id = id;
		this.displayName = displayName;
		this.briefing = briefing;
		this.mapWidth = mapWidth;
		this.mapHeight = mapHeight;
		this.terrain = terrain;
		this.legacyTerrain = legacyTerrain;
		this.sides = sides;
		this.victory = victory;
		this.economy = economy;
		this.aiHint = aiHint;
	}

	public function build():MissionState {
		var terrainCopy:Array<Array<TerrainKind>> = [];
		for (row in terrain) terrainCopy.push(row.copy());
		var sidesCopy:Array<SideDef> = [];
		for (s in sides) {
			var unitsCopy:Array<UnitPlacement> = [];
			for (u in s.units) unitsCopy.push(new UnitPlacement(u.unitType, u.x, u.y, u.hp, u.ammo, u.provisions, u.count));
			var tilesCopy:Array<{x:Int, y:Int}> = [];
			for (t in s.ownedTiles) tilesCopy.push({x: t.x, y: t.y});
			sidesCopy.push(new SideDef(s.id, s.displayName, s.isAi, unitsCopy, s.startingFunds, tilesCopy));
		}
		return new MissionState(id, mapWidth, mapHeight, terrainCopy, legacyTerrain, sidesCopy, victory);
	}

	// Returns first error string, or null if valid. Phase 1 validation only checks
	// fields it actually consumes plus a few sanity bounds for forward compat.
	public function validate():Null<String> {
		if (sides.length < 2) return 'mission must have at least 2 sides';
		var seenIds = new Map<String, Bool>();
		for (s in sides) {
			if (seenIds.exists(s.id)) return 'duplicate side id ${s.id}';
			seenIds.set(s.id, true);
			if (s.units.length == 0) return 'side ${s.id} has no units';
			for (u in s.units) {
				if (u.count <= 0) return 'unit count must be positive (side ${s.id})';
				if (u.hp < 1 || u.hp > 100) return 'unit hp ${u.hp} out of range 1..100 (side ${s.id})';
			}
		}
		// Phase-1.5+ position/dimension checks (deferred — only enforced when those
		// fields are actually honored). Skip for now.
		return null;
	}
}
