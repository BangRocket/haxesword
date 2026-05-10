package game.campaign;

import game.exploration.MapTile.TerrainType;

class MissionState {
	public var missionId:String;
	public var mapWidth:Int;
	public var mapHeight:Int;
	public var terrain:Array<Array<TerrainKind>>;
	public var legacyTerrain:TerrainType;
	public var sides:Array<SideDef>;
	public var victory:VictoryCondition;
	public var turnNumber:Int;

	public function new(missionId:String, mapWidth:Int, mapHeight:Int,
	                    terrain:Array<Array<TerrainKind>>,
	                    legacyTerrain:TerrainType,
	                    sides:Array<SideDef>,
	                    victory:VictoryCondition) {
		this.missionId = missionId;
		this.mapWidth = mapWidth;
		this.mapHeight = mapHeight;
		this.terrain = terrain;
		this.legacyTerrain = legacyTerrain;
		this.sides = sides;
		this.victory = victory;
		this.turnNumber = 1;
	}
}
