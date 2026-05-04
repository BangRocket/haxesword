package game.screen;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.screen.Menu;
import strategy.army.CreatureStack;
import strategy.core.Player;
import strategy.core.Resources;
import strategy.world.Faction;
import strategy.world.Hero;
import strategy.world.Town;

class TownScreen extends Menu {
	public static inline var ROW_Y0 = 56;
	public static inline var ROW_H = 16;

	var town:Town;
	var player:Player;
	var hero:Hero;
	var statusLine:String = "";

	public function new(town:Town, player:Player, hero:Hero) {
		super();
		this.town = town;
		this.player = player;
		this.hero = hero;
	}

	override public function tick():Void {
		if (input.menu.clicked || input.townScreen.clicked) {
			closeMenu();
			return;
		}
		if (!input.leftClick.clicked) return;

		// Hit-test the dwelling rows.
		var defs = Faction.dwellings(town.faction);
		var mx = input.mouseX, my = input.mouseY;
		for (i in 0...town.dwellings.length) {
			var rowY = ROW_Y0 + i * ROW_H;
			if (my < rowY || my >= rowY + ROW_H) continue;
			handleRowClick(i, mx);
			return;
		}
	}

	function handleRowClick(i:Int, mx:Int):Void {
		var d = town.dwellings[i];
		var def = Faction.dwellings(town.faction)[i];
		if (!d.built) {
			// Click anywhere on the row to attempt build.
			if (town.hasBuiltToday) { statusLine = "Already built today."; return; }
			if (!player.resources.canAfford(def.buildCost)) { statusLine = "Not enough resources."; return; }
			player.resources.deduct(def.buildCost);
			d.built = true;
			d.available = def.weeklyGrowth; // first-build seeds one week's growth
			town.hasBuiltToday = true;
			statusLine = 'Built ${def.creature.name} dwelling.';
		} else {
			// Hire 1 from this dwelling.
			if (d.available <= 0) { statusLine = "No creatures available."; return; }
			if (!player.resources.canAfford(def.creatureCost)) { statusLine = "Not enough gold."; return; }
			player.resources.deduct(def.creatureCost);
			d.available--;
			addToHeroArmy(def.creature);
			statusLine = 'Hired 1 ${def.creature.name}.';
		}
	}

	function addToHeroArmy(c):Void {
		// Compare by creature.id so post-save-load merges still work.
		for (s in hero.army.stacks) {
			if (s.creature.id == c.id) { s.count++; return; }
		}
		hero.army.stacks.push(new CreatureStack(c, 1));
	}

	function closeMenu():Void {
		var g:game.Game = cast engine;
		g.setMenu(null);
	}

	override public function render(screen:Screen):Void {
		screen.clear(0xFF181c20);

		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);
		var ok  = Color.get(0, 252, 252, 252);
		var bad = Color.get(0, 522, 522, 522);

		Font.draw('${town.name}  (${Faction.name(town.faction)})  owner: ${town.owner < 0 ? "neutral" : (town.owner == 0 ? "you" : "rival")}',
			screen, 0, 0, col);
		Font.draw('Au:${player.resources.gold}  Wd:${player.resources.wood}  Or:${player.resources.ore}  Cr:${player.resources.crystal}',
			screen, 0, 12, col);
		Font.draw('Visiting: ${hero.name}   army:${stackSummary()}', screen, 0, 24, dim);
		Font.draw("Dwellings (click row to build/hire):", screen, 0, 44, col);

		var defs = Faction.dwellings(town.faction);
		for (i in 0...town.dwellings.length) {
			var d = town.dwellings[i];
			var def = defs[i];
			var y = ROW_Y0 + i * ROW_H;
			if (d.built) {
				var rowCol = d.available > 0 && player.resources.canAfford(def.creatureCost) ? ok : dim;
				Font.draw('T${i+1} ${def.creature.name}  built  avail ${d.available}  hire ${def.creatureCost.gold}g',
					screen, 4, y, rowCol);
			} else {
				var afford = player.resources.canAfford(def.buildCost);
				var rowCol = afford && !town.hasBuiltToday ? col : bad;
				Font.draw('T${i+1} ${def.creature.name}  NOT BUILT  cost ${costStr(def.buildCost)}',
					screen, 4, y, rowCol);
			}
		}

		Font.draw(statusLine, screen, 0, screen.h - 16, dim);
		Font.draw("[Esc] or [T] to leave", screen, 0, screen.h - 8, col);
	}

	function stackSummary():String {
		if (hero.army.stacks.length == 0) return "—";
		var parts = [];
		for (s in hero.army.stacks) parts.push('${s.count}${s.creature.name.charAt(0)}');
		return parts.join(" ");
	}

	static function costStr(r:Resources):String {
		var parts = [];
		if (r.gold    > 0) parts.push('${r.gold}g');
		if (r.wood    > 0) parts.push('${r.wood}w');
		if (r.ore     > 0) parts.push('${r.ore}o');
		if (r.crystal > 0) parts.push('${r.crystal}cr');
		if (r.gems    > 0) parts.push('${r.gems}gm');
		if (r.sulfur  > 0) parts.push('${r.sulfur}sl');
		if (r.mercury > 0) parts.push('${r.mercury}hg');
		return parts.join(" ");
	}
}
