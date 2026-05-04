package strategy.army;

class Creatures {
	public static var PIKEMAN:Creature;
	public static var ARCHER:Creature;
	public static var GOBLIN:Creature;
	public static var WOLF:Creature;
	public static var SWORDSMAN:Creature;
	public static var CAVALIER:Creature;

	static var initialized = false;
	public static function init():Void {
		if (initialized) return;
		initialized = true;
		PIKEMAN   = new Creature(1, "Pikeman",   4,  5,  1,  3,  10,  4, false, 0,  false, 1);
		ARCHER    = new Creature(2, "Archer",    6,  3,  2,  3,  10,  4, true,  12, false, 2);
		GOBLIN    = new Creature(3, "Goblin",    4,  2,  1,  2,  5,   5, false, 0,  false, 1);
		WOLF      = new Creature(4, "Wolf",      6,  2,  2,  4,  10,  6, false, 0,  false, 2);
		SWORDSMAN = new Creature(5, "Swordsman", 10, 10, 6,  9,  35,  5, false, 0,  false, 3);
		CAVALIER  = new Creature(6, "Cavalier",  15, 15, 15, 25, 100, 7, false, 0,  false, 4);
	}
}
