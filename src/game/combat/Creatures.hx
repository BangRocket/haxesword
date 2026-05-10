package game.combat;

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
		PIKEMAN   = new Creature(1, "Pikeman",    10, false, 1);
		ARCHER    = new Creature(2, "Archer",     10, false, 2);
		GOBLIN    = new Creature(3, "Goblin",      5, false, 1);
		WOLF      = new Creature(4, "Wolf",       10, false, 2);
		SWORDSMAN = new Creature(5, "Swordsman",  35, false, 3);
		CAVALIER  = new Creature(6, "Cavalier",  100, false, 4);
	}
}
