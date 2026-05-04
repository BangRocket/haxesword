package engine.level.tile;

import engine.entity.Entity;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.level.Level;
import engine.utils.Random;
import game.level.tile.GrassTile;
import game.level.tile.RockTile;
import game.level.tile.WaterTile;
import game.level.tile.DirtTile;
import game.level.tile.SandTile;
import game.level.tile.HoleTile;
import game.level.tile.StairsTile;

class Tile {
	public static var tickCount:Int = 0;
	public static var terrainSheetIdx:Int = -1;
	public var random:Random = new Random();

	public static var tiles:Array<Tile> = [for (i in 0...256) null];
	public static var grass:Tile;
	public static var rock:Tile;
	public static var water:Tile;
	public static var dirt:Tile;
	public static var sand:Tile;
	public static var hole:Tile;
	public static var stairsDown:Tile;
	public static var stairsUp:Tile;

	static var initialized:Bool = false;
	public static function init():Void {
		if (initialized) return;
		initialized = true;
		grass      = new GrassTile(0);
		rock       = new RockTile(1);
		water      = new WaterTile(2);
		dirt       = new DirtTile(5);
		sand       = new SandTile(6);
		hole       = new HoleTile(8);
		stairsDown = new StairsTile(14, false);
		stairsUp   = new StairsTile(15, true);
	}

	public var id:Int;
	public var spriteId:SpriteId = SpriteId.NONE;

	public var connectsToGrass:Bool = false;
	public var connectsToSand:Bool = false;
	public var connectsToWater:Bool = false;

	public function new(id:Int) {
		this.id = id & 0xff;
		if (tiles[id] != null) throw "Duplicate tile ids!";
		tiles[id] = this;
	}

	public function render(screen:Screen, level:Level, x:Int, y:Int) {}

	public function mayPass(level:Level, x:Int, y:Int, e:Entity):Bool {
		return true;
	}

	public function tick(level:Level, xt:Int, yt:Int) {}
}
