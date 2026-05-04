package game.screen;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.screen.Menu;
import game.exploration.Hero;

/**
 * Phase 17: HoMM3-style stat-pick dialog. On level-up the hero is
 * presented with two random stat choices (out of attack/defense/
 * spellPower/knowledge). Clicking one applies it and closes the menu.
 */
class LevelUpScreen extends Menu {
	public static inline var ROW_Y0 = 80;
	public static inline var ROW_H = 16;

	var hero:Hero;
	var optionA:Int;
	var optionB:Int;

	public function new(hero:Hero) {
		super();
		this.hero = hero;
		// Pick two distinct stat indices in [0, 4).
		var rnd = Std.int(Math.random() * 4);
		var rnd2 = (rnd + 1 + Std.int(Math.random() * 3)) % 4;
		optionA = rnd;
		optionB = rnd2;
	}

	override public function tick():Void {
		if (!input.leftClick.clicked) return;
		var my = input.mouseY;
		if (my >= ROW_Y0 && my < ROW_Y0 + ROW_H) {
			apply(optionA);
			closeMenu();
		} else if (my >= ROW_Y0 + ROW_H && my < ROW_Y0 + ROW_H * 2) {
			apply(optionB);
			closeMenu();
		}
	}

	function apply(stat:Int):Void {
		switch (stat) {
			case 0: hero.attack++;
			case 1: hero.defense++;
			case 2: hero.spellPower++;
			case 3: hero.knowledge++;
		}
	}

	function closeMenu():Void {
		var g:game.Game = cast engine;
		g.setMenu(null);
		g.onLevelUpResolved();
	}

	override public function render(screen:Screen):Void {
		screen.clear(0xFF181c20);
		var col  = Color.get(0, 555, 555, 555);
		var pick = Color.get(0, 252, 252, 252);
		Font.draw('${hero.name} reached level ${hero.level}!', screen, 8, 24, col);
		Font.draw("Pick a stat to improve:", screen, 8, 56, col);
		Font.draw('  A) ${statName(optionA)} +1', screen, 8, ROW_Y0,            pick);
		Font.draw('  B) ${statName(optionB)} +1', screen, 8, ROW_Y0 + ROW_H,    pick);
		Font.draw("(click a row)", screen, 8, screen.h - 16, col);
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
