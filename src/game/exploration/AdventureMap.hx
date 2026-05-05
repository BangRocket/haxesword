package game.exploration;

import engine.level.Level;
import engine.level.tile.Tile;
import game.exploration.MapTile.TerrainType;

/**
 * A single map in the World graph. Replaces engine.level.Level long-term.
 * For now extends Level so existing tile renderers (which take a Level) keep
 * working until they're rewritten in a later phase.
 */
class AdventureMap extends Level {
	public var nativeFaction:Int;
	public var mapTiles:Array<MapTile>;
	public var objects:Array<MapObject>;
	public var mapIdx:Int = 0; // assigned by World on construction

	public function new(w:Int, h:Int, nativeFaction:Int = 0) {
		super(w, h);
		this.nativeFaction = nativeFaction;
		this.mapTiles = [for (_ in 0...w * h) new MapTile(Grass, 100, true)];
		this.objects = [null];
	}

	public inline function inBounds(x:Int, y:Int):Bool return x >= 0 && y >= 0 && x < w && y < h;

	public inline function mapTile(x:Int, y:Int):MapTile return mapTiles[x + y * w];

	public function setStair(x:Int, y:Int, s:StairLink):Void {
		mapTile(x, y).stairLink = s;
	}

	public function addObject(o:MapObject):Int {
		o.mapIdx = mapIdx;
		var id = objects.length;
		objects.push(o);
		mapTile(o.x, o.y).objectId = id;
		return id;
	}

	/**
	 * Stamp a rendering tile + matching strategy MapTile at (x, y).
	 * Used by demo map authors and (later) the procedural generator.
	 */
	public function stamp(x:Int, y:Int, terrain:TerrainType, renderTile:Tile, movementCost:Int = 100, passable:Bool = true):Void {
		setTile(x, y, renderTile, 0);
		var t = mapTile(x, y);
		t.terrain = terrain;
		t.movementCost = movementCost;
		t.passable = passable;
	}
}
