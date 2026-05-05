package game.screen;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import game.combat.CreatureStack;
import game.core.Player;
import game.core.Resources;
import game.exploration.Faction;
import game.exploration.Hero;
import game.exploration.Town;

/**
 * Mouse-driven debug town screen. Each dwelling is a clickable row;
 * the row click builds it if not built (and affordable), or hires
 * one creature if built. Esc / T closes back to adventure.
 */
class TownScreen extends DebugMenu {
	var town:Town;
	var player:Player;
	var hero:Hero;

	public function new(town:Town, player:Player, hero:Hero) {
		super('${town.name} (${Faction.name(town.faction)})');
		this.town = town;
		this.player = player;
		this.hero = hero;
		subtitle = 'owner: ${town.owner < 0 ? "neutral" : (town.owner == 0 ? "you" : "rival")}    visiting: ${hero.name}';
		buildItems();
	}

	override public function listRowY0():Int return 56;

	override public function tick():Void {
		if (input.townScreen.clicked) { closeMenu(); return; }
		super.tick();
	}

	function buildItems():Void {
		items = [];
		var defs = Faction.dwellings(town.faction);
		for (i in 0...town.dwellings.length) {
			var d = town.dwellings[i];
			var def = defs[i];
			var idx = i;
			if (d.built) {
				var canHire = d.available > 0 && player.resources.canAfford(def.creatureCost);
				add(new DebugMenuItem(
					'T${i+1} ${def.creature.name}   built   avail ${d.available}   hire ${def.creatureCost.gold}g',
					function() hire(idx),
					"",
					canHire));
			} else {
				var afford = player.resources.canAfford(def.buildCost) && !town.hasBuiltToday;
				add(new DebugMenuItem(
					'T${i+1} ${def.creature.name}   NOT BUILT   cost ${costStr(def.buildCost)}',
					function() build(idx),
					"",
					afford));
			}
		}
	}

	function build(i:Int):Void {
		var d = town.dwellings[i];
		var def = Faction.dwellings(town.faction)[i];
		if (town.hasBuiltToday) { statusLine = "Already built today."; return; }
		if (!player.resources.canAfford(def.buildCost)) { statusLine = "Not enough resources."; return; }
		player.resources.deduct(def.buildCost);
		d.built = true;
		d.available = def.weeklyGrowth;
		town.hasBuiltToday = true;
		statusLine = 'Built ${def.creature.name} dwelling.';
		buildItems();
	}

	function hire(i:Int):Void {
		var d = town.dwellings[i];
		var def = Faction.dwellings(town.faction)[i];
		if (d.available <= 0) { statusLine = "No creatures available."; return; }
		if (!player.resources.canAfford(def.creatureCost)) { statusLine = "Not enough gold."; return; }
		player.resources.deduct(def.creatureCost);
		d.available--;
		addToHeroArmy(def.creature);
		statusLine = 'Hired 1 ${def.creature.name}.';
		buildItems();
	}

	function addToHeroArmy(c):Void {
		for (s in hero.army.stacks) {
			if (s.creature.id == c.id) { s.count++; return; }
		}
		hero.army.stacks.push(new CreatureStack(c, 1));
	}

	override function renderHeader(screen:Screen):Void {
		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);
		Font.draw(title, screen, DebugMenu.ROW_X, 8, col);
		Font.draw(subtitle, screen, DebugMenu.ROW_X, 18, dim);
		Font.draw('Au:${player.resources.gold}  Wd:${player.resources.wood}  Or:${player.resources.ore}  Cr:${player.resources.crystal}',
			screen, DebugMenu.ROW_X, 30, col);
		Font.draw('army: ${stackSummary()}', screen, DebugMenu.ROW_X, 40, dim);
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
