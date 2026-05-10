package game.combat;

class BattleGrid {
	public static inline var W = 24;
	public static inline var H = 16;
	public static inline var CELL = 64;

	public static var NEIGHBORS:Array<{dx:Int, dy:Int}> = [
		{dx:  0, dy: -1},
		{dx:  1, dy:  0},
		{dx:  0, dy:  1},
		{dx: -1, dy:  0},
	];

	public var obstacles:Array<BattleObstacle>;
	public var occupants:Array<BattleUnit>;
	public var terrain:Array<TerrainProfile>;
	// Per-cell elevation: -1 valley, 0 ground, +1 hill, +2 mountain.
	// Independent of terrain type so woods can sit on a hill, etc.
	public var elevation:Array<Int>;
	// Marks cells that connect adjacent elevations. Movement / vision rules
	// keyed off this come later; for now the data is here so the renderer
	// and seedTerrain can place + show them.
	public var ramp:Array<Bool>;
	// Optional sprite name (from terrain.json) to stamp on top of the base
	// tile. When set, the elevation system uses pre-shaped tile patterns
	// (small/medium/large plus) drawn from `terrain_16` instead of the
	// fallback color tints. Null => fall back to color.
	public var elevationTile:Array<String>;
	public var weather:Weather;

	public function new() {
		obstacles = [];
		occupants = [for (_ in 0...(W * H)) null];
		terrain   = [for (_ in 0...(W * H)) TerrainProfile.plain()];
		elevation = [for (_ in 0...(W * H)) 0];
		ramp      = [for (_ in 0...(W * H)) false];
		elevationTile = [for (_ in 0...(W * H)) null];
		weather   = Clear;
	}

	public inline function elevationAt(x:Int, y:Int):Int {
		return inBounds(x, y) ? elevation[cellIndex(x, y)] : 0;
	}
	public inline function setElevation(x:Int, y:Int, level:Int):Void {
		if (inBounds(x, y)) elevation[cellIndex(x, y)] = level;
	}
	public inline function isRamp(x:Int, y:Int):Bool {
		return inBounds(x, y) && ramp[cellIndex(x, y)];
	}
	public inline function setRamp(x:Int, y:Int, on:Bool):Void {
		if (inBounds(x, y)) ramp[cellIndex(x, y)] = on;
	}
	public inline function setElevationTile(x:Int, y:Int, name:String):Void {
		if (inBounds(x, y)) elevationTile[cellIndex(x, y)] = name;
	}

	public inline function inBounds(x:Int, y:Int):Bool return x >= 0 && y >= 0 && x < W && y < H;
	public inline function cellIndex(x:Int, y:Int):Int return x + y * W;

	public inline function terrainAt(x:Int, y:Int):TerrainProfile {
		return inBounds(x, y) ? terrain[cellIndex(x, y)] : TerrainProfile.plain();
	}

	public inline function setTerrain(x:Int, y:Int, t:TerrainProfile):Void {
		if (inBounds(x, y)) terrain[cellIndex(x, y)] = t;
	}

	public function unitAt(x:Int, y:Int):Null<BattleUnit> {
		if (!inBounds(x, y)) return null;
		return occupants[cellIndex(x, y)];
	}

	public function obstacleAt(x:Int, y:Int):Null<BattleObstacle> {
		for (o in obstacles) if (o.x == x && o.y == y) return o;
		return null;
	}

	public function isPassable(x:Int, y:Int, mt:TacticalMovementType):Bool {
		if (!inBounds(x, y)) return false;
		if (occupants[cellIndex(x, y)] != null) return false;
		if (moveCostFor(x, y, mt) <= 0) return false;
		var o = obstacleAt(x, y);
		return o == null || !o.blocksMovement;
	}

	/**
	 * AW-style pass-through: allies don't block transit, only landing.
	 * Use this for BFS step expansion; the landing-cell check still
	 * requires `occupants[idx] == null`.
	 */
	public function canPathThrough(x:Int, y:Int, mt:TacticalMovementType, ourSide:Side):Bool {
		if (!inBounds(x, y)) return false;
		var occ = occupants[cellIndex(x, y)];
		if (occ != null && occ.side != ourSide) return false;
		if (moveCostFor(x, y, mt) <= 0) return false;
		var o = obstacleAt(x, y);
		return o == null || !o.blocksMovement;
	}

	public inline function moveCostFor(x:Int, y:Int, mt:TacticalMovementType):Int {
		return inBounds(x, y)
			? WeatherCosts.adjustedCost(terrain[cellIndex(x, y)], mt, weather)
			: -1;
	}

	public function hasLineOfSight(x0:Int, y0:Int, x1:Int, y1:Int):Bool {
		// Bresenham over intermediate cells only — endpoints are always visible
		// to themselves (the shooter and the target tile).
		var dx = x1 - x0; if (dx < 0) dx = -dx;
		var dy = y1 - y0; if (dy < 0) dy = -dy;
		var sx = x0 < x1 ? 1 : -1;
		var sy = y0 < y1 ? 1 : -1;
		var err = dx - dy;
		var x = x0, y = y0;
		while (x != x1 || y != y1) {
			var e2 = 2 * err;
			if (e2 > -dy) { err -= dy; x += sx; }
			if (e2 <  dx) { err += dx; y += sy; }
			if (x == x1 && y == y1) break;
			if (!inBounds(x, y)) return false;
			if (terrain[cellIndex(x, y)].blocksSight) return false;
		}
		return true;
	}

	public function placeUnit(u:BattleUnit):Void {
		occupants[cellIndex(u.x, u.y)] = u;
		if (u.isLarge()) occupants[cellIndex(u.tailX(), u.tailY())] = u;
	}

	public function moveUnit(u:BattleUnit, nx:Int, ny:Int, ?nfacing:Null<Int>):Void {
		occupants[cellIndex(u.x, u.y)] = null;
		if (u.isLarge()) occupants[cellIndex(u.tailX(), u.tailY())] = null;
		u.x = nx;
		u.y = ny;
		if (nfacing != null) u.facing = nfacing;
		placeUnit(u);
	}

	public function removeUnit(u:BattleUnit):Void {
		if (inBounds(u.x, u.y)) occupants[cellIndex(u.x, u.y)] = null;
		if (u.isLarge() && inBounds(u.tailX(), u.tailY())) occupants[cellIndex(u.tailX(), u.tailY())] = null;
	}
}
