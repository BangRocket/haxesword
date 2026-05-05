package game.exploration;

class World {
	public var maps:Array<AdventureMap>;
	public var stairs:Array<StairLink>;
	public var stairsByMap:Array<Array<StairLink>>;

	public function new(maps:Array<AdventureMap>) {
		this.maps = maps;
		for (i in 0...maps.length) maps[i].mapIdx = i;
		this.stairs = [];
		this.stairsByMap = [for (_ in maps) []];
	}

	public function addStair(s:StairLink):Void {
		stairs.push(s);
		stairsByMap[s.a.map].push(s);
		if (!s.oneWay && s.a.map != s.b.map) stairsByMap[s.b.map].push(s);
		maps[s.a.map].setStair(s.a.x, s.a.y, s);
		if (!s.oneWay) maps[s.b.map].setStair(s.b.x, s.b.y, s);
	}

	public function findStairAt(mapIdx:Int, x:Int, y:Int):Null<StairLink> {
		for (s in stairsByMap[mapIdx]) {
			if (s.a.map == mapIdx && s.a.x == x && s.a.y == y) return s;
			if (!s.oneWay && s.b.map == mapIdx && s.b.x == x && s.b.y == y) return s;
		}
		return null;
	}
}
