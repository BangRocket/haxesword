package engine.level.levelgen;

import engine.level.tile.Tile;

class LevelGen {
	public static function createFlatGrass(w:Int, h:Int):Array<Array<Int>> {
		var map = [for (_ in 0...w * h) Tile.grass.id];
		var data = [for (_ in 0...w * h) 0];
		var groundMap = [for (_ in 0...w * h) Tile.grass.id];
		return [map, data, groundMap];
	}
}
