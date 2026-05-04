package game.exploration;

class MapTile {
	public var terrain:TerrainType;
	public var movementCost:Int;
	public var passable:Bool;
	public var stairLink:Null<StairLink>;
	public var objectId:Int;

	public function new(terrain:TerrainType, cost:Int, passable:Bool) {
		this.terrain = terrain;
		this.movementCost = cost;
		this.passable = passable;
		this.objectId = 0;
	}
}

enum abstract TerrainType(Int) from Int to Int {
	var Grass = 0;
	var Dirt = 1;
	var Sand = 2;
	var Snow = 3;
	var Swamp = 4;
	var Rough = 5;
	var Lava = 6;
	var Water = 7;
	var Road = 8;
	var Rock = 9;
	var Wall = 10;
}
