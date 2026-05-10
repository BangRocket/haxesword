package game.screen;

import game.exploration.Hero;

/**
 * Phase 17: HoMM3-style stat-pick dialog. On level-up the hero is
 * presented with two random stat choices (out of attack/defense/
 * spellPower/knowledge). Mouse-driven debug ui until proper UI lands.
 */
class LevelUpScreen extends DebugMenu {
	var hero:Hero;
	var optionA:Int;
	var optionB:Int;
	public var onResolved:Void->Void = null;

	public function new(hero:Hero) {
		super('${hero.name} reached level ${hero.level}!');
		subtitle = "Click a stat to improve.";
		canEscape = false;
		this.hero = hero;
		var rnd = Std.int(Math.random() * 4);
		var rnd2 = (rnd + 1 + Std.int(Math.random() * 3)) % 4;
		optionA = rnd;
		optionB = rnd2;
		add(new DebugMenuItem('${statName(optionA)}  +1', function() pick(optionA)));
		add(new DebugMenuItem('${statName(optionB)}  +1', function() pick(optionB)));
	}

	function pick(stat:Int):Void {
		switch (stat) {
			case 0: hero.attack++;
			case 1: hero.defense++;
			case 2: hero.spellPower++;
			case 3: hero.knowledge++;
		}
		closeMenu();
		if (onResolved != null) onResolved();
	}

	static function statName(i:Int):String {
		return switch (i) {
			case 0: "Attack";
			case 1: "Defense";
			case 2: "SpellPower";
			case 3: "Knowledge";
			default: "?";
		};
	}
}
