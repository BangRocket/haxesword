package game.combat;

import engine.gfx.Color;

/**
 * Battle-layer tile profile: defense cover, palette tint, and the
 * movement-type cost vector. Costs are indexed by TacticalMovementType
 * (Foot=0, Boot=1, Tires=2, Treads=3, Sea=4, Lander=5, Air=6).
 * A value <= 0 means the movement type cannot enter the tile.
 */
class TerrainProfile {
	public var name:String;
	public var cover:Int;
	public var tint:Int;
	public var costs:Array<Int>;
	public var blocksSight:Bool;
	// AW Woods/Reef rule: enemy units inside this terrain are hidden in
	// FoW unless an allied unit is directly adjacent.
	public var hideFow:Bool;

	public function new(name:String, cover:Int, ?tint:Int, ?costs:Array<Int>) {
		if (tint == null) tint = Color.get(0, 232, 232, 232);
		if (costs == null) costs = [1, 1, 1, 1, -1, -1, 1];
		this.name = name;
		this.cover = cover;
		this.tint = tint;
		this.costs = costs;
		this.blocksSight = false;
		this.hideFow = false;
	}

	public inline function costFor(mt:TacticalMovementType):Int return costs[cast mt];
	public inline function passableFor(mt:TacticalMovementType):Bool return costs[cast mt] > 0;

	// Cost vectors mirror the AW terrain × movement-type matrix.
	//                                              Foot  Boot  Tires  Treads  Sea  Lander  Air
	public static function plain():TerrainProfile
		return new TerrainProfile("Plain",    1, Color.get(0, 232, 232, 232), [   1,   1,    2,     1,  -1,    -1,   1]);
	public static function road():TerrainProfile
		return new TerrainProfile("Road",     0, Color.get(0, 442, 432, 322), [   1,   1,    1,     1,  -1,    -1,   1]);
	public static function woods():TerrainProfile {
		var p = new TerrainProfile("Woods",   2, Color.get(0, 121, 232, 121), [   1,   1,    3,     2,  -1,    -1,   1]);
		p.hideFow = true;
		return p;
	}
	public static function rough():TerrainProfile
		return new TerrainProfile("Rough",    2, Color.get(0, 332, 322, 222), [   2,   1,   -1,    -1,  -1,    -1,   1]);
	public static function water():TerrainProfile
		return new TerrainProfile("Water",    0, Color.get(0, 224, 234, 245), [  -1,  -1,   -1,    -1,   1,     1,   1]);
	public static function shoal():TerrainProfile
		return new TerrainProfile("Shoal",    0, Color.get(0, 443, 433, 332), [   1,   1,    1,     1,  -1,     1,   1]);
	public static function river():TerrainProfile
		return new TerrainProfile("River",    0, Color.get(0, 124, 235, 245), [   2,   1,   -1,    -1,  -1,    -1,   1]);
	public static function bridge():TerrainProfile
		return new TerrainProfile("Bridge",   0, Color.get(0, 432, 322, 211), [   1,   1,    1,     1,  -1,    -1,   1]);
}
