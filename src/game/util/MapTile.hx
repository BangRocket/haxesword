package game.util;

// Only the TerrainType enum survives the strategic-layer cleanup.
// The legacy MapTile class is gone; combat code uses TerrainType
// directly via `game.util.MapTile.TerrainType`.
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
