package strategy.combat;

class Spells {
	public static var MAGIC_ARROW:Spell;

	static var initialized = false;
	public static function init():Void {
		if (initialized) return;
		initialized = true;
		MAGIC_ARROW = new Spell(1, "Magic Arrow", 5, 10);
	}
}
