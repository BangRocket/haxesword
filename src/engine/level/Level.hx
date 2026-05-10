package engine.level;

import engine.gfx.Screen;
import engine.level.levelgen.LevelGen;
import engine.level.tile.Tile;

class Level {
	public var w:Int;
	public var h:Int;

	public var tiles:Array<Int>;
	public var data:Array<Int>;
	public var groundTiles:Array<Int>;

	public var grassColor:Int = 141;
	public var dirtColor:Int = 322;
	public var sandColor:Int = 550;

	public function new(w:Int, h:Int) {
		this.w = w;
		this.h = h;
		var maps = LevelGen.createFlatGrass(w, h);
		tiles = maps[0];
		data = maps[1];
		groundTiles = maps[2];
	}

	public inline function getTile(x:Int, y:Int):Tile {
		if (x < 0 || y < 0 || x >= w || y >= h) return Tile.rock;
		return Tile.tiles[tiles[x + y * w]];
	}

	public inline function setTile(x:Int, y:Int, tile:Tile, dataVal:Int):Void {
		if (x < 0 || y < 0 || x >= w || y >= h) return;
		tiles[x + y * w] = tile.id;
		data[x + y * w] = dataVal;
	}

	public inline function getData(x:Int, y:Int):Int {
		if (x < 0 || y < 0 || x >= w || y >= h) return 0;
		return data[x + y * w];
	}

	public inline function setData(x:Int, y:Int, val:Int):Void {
		if (x < 0 || y < 0 || x >= w || y >= h) return;
		data[x + y * w] = val;
	}

	public function tick():Void {
		Tile.tickCount++;
	}

	public function renderBackground(screen:Screen, xScroll:Int, yScroll:Int, tileW:Int = 16, tileH:Int = 16, vpX:Int = 0, vpY:Int = 0, vpW:Int = -1, vpH:Int = -1):Void {
		if (vpW < 0) vpW = screen.w;
		if (vpH < 0) vpH = screen.h;
		var xo = Std.int(xScroll / tileW);
		var yo = Std.int(yScroll / tileH);
		var ww = Std.int((vpW + tileW - 1) / tileW);
		var hh = Std.int((vpH + tileH - 1) / tileH);
		screen.setOffset(xScroll - vpX, yScroll - vpY);
		for (y in yo...(yo + hh + 1)) {
			for (x in xo...(xo + ww + 1)) {
				if (x < 0 || y < 0 || x >= w || y >= h) continue;
				getTile(x, y).render(screen, this, x, y);
			}
		}
		screen.setOffset(0, 0);
	}
}
