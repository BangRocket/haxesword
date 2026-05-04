package strategy.combat;

class BattleGrid {
	public static inline var W = 15;
	public static inline var H = 11;
	public static inline var CELL = 16;

	public static var NEIGHBORS:Array<{dx:Int, dy:Int}> = [
		{dx:  0, dy: -1},
		{dx:  1, dy:  0},
		{dx:  0, dy:  1},
		{dx: -1, dy:  0},
	];

	public var obstacles:Array<BattleObstacle>;
	public var occupants:Array<BattleUnit>;

	public function new() {
		obstacles = [];
		occupants = [for (_ in 0...(W * H)) null];
	}

	public inline function inBounds(x:Int, y:Int):Bool return x >= 0 && y >= 0 && x < W && y < H;
	public inline function cellIndex(x:Int, y:Int):Int return x + y * W;

	public function unitAt(x:Int, y:Int):Null<BattleUnit> {
		if (!inBounds(x, y)) return null;
		return occupants[cellIndex(x, y)];
	}

	public function obstacleAt(x:Int, y:Int):Null<BattleObstacle> {
		for (o in obstacles) if (o.x == x && o.y == y) return o;
		return null;
	}

	public function isPassable(x:Int, y:Int):Bool {
		if (!inBounds(x, y)) return false;
		if (occupants[cellIndex(x, y)] != null) return false;
		var o = obstacleAt(x, y);
		return o == null || !o.blocksMovement;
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
