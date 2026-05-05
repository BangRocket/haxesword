package game.screen;

import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.core.Screen;
import game.Game;
import game.SaveLoad;
import game.combat.Creature;
import game.combat.CreatureStack;
import game.combat.Creatures;
import game.exploration.Fog;

/**
 * HaxeUI-based debug panel. Shows live game state and exposes one-shot
 * debug actions (give resources, level a hero, toggle fog, etc.).
 * Toggle with F10. Backend: haxeui-heaps; the panel renders into the
 * h2d scene Heaps already manages.
 */
class HaxeUiDebugMenu {
	public var window:Dialog;
	var game:Game;

	var stateLabel:Label;
	var resourcesLabel:Label;
	var heroLabel:Label;
	var fogCheck:CheckBox;
	var overlayCheck:CheckBox;

	var attached:Bool = false;

	public function new(game:Game) {
		this.game = game;
		buildUi();
	}

	public var visible(get, never):Bool;
	function get_visible():Bool return attached;

	public function toggle():Void {
		if (attached) hide(); else show();
	}

	public function show():Void {
		if (attached) return;
		Screen.instance.addComponent(window);
		attached = true;
		refresh();
	}

	public function hide():Void {
		if (!attached) return;
		Screen.instance.removeComponent(window);
		attached = false;
	}

	public function refresh():Void {
		if (!attached) return;
		var gs = game.gameState;
		if (gs == null) {
			stateLabel.text = "(no game state)";
			return;
		}
		var cal = gs.calendar();
		var current = gs.currentPlayer();
		var phase = gs.turnController.phase;
		var phaseLabel = switch (phase) {
			case PlayerTurn(id): id == gs.turnController.humanPlayerId ? "Human turn" : "AI turn";
			case NewDay: "New day";
		};
		stateLabel.text = 'Day ${cal.day}  (W${cal.week()} M${cal.month()})\n'
			+ 'Player: ${current.name}\n'
			+ 'Phase:  ${phaseLabel}';

		var r = current.resources;
		resourcesLabel.text = 'Au:${r.gold}  Wd:${r.wood}  Or:${r.ore}\n'
			+ 'Cr:${r.crystal}  Gm:${r.gems}  Sl:${r.sulfur}  Hg:${r.mercury}';

		var h = game.hero;
		if (h != null) {
			heroLabel.text = '${h.name}  lvl ${h.level} (xp ${h.experience})\n'
				+ 'MP ${h.movementRemaining}/${h.maxMovement}\n'
				+ 'Mana ${h.mana}/${h.knowledge * 10}\n'
				+ 'A${h.attack} D${h.defense} P${h.spellPower} K${h.knowledge}';
		} else {
			heroLabel.text = "(no hero)";
		}
	}

	function buildUi():Void {
		window = new Dialog();
		window.title = "Debug Menu (F10)";
		window.width = 320;
		window.height = 480;
		window.left = 8;
		window.top = 8;

		var box = new VBox();
		box.percentWidth = 100;

		stateLabel = makeLabel(box, "(state)");
		divider(box, "Resources (current player)");
		resourcesLabel = makeLabel(box, "(resources)");

		row(box, [
			button("+1000 g",  function() addRes("gold",    1000)),
			button("+10 w",    function() addRes("wood",    10)),
			button("+10 o",    function() addRes("ore",     10)),
		]);
		row(box, [
			button("+5 cr",    function() addRes("crystal", 5)),
			button("+5 gm",    function() addRes("gems",    5)),
			button("+5 sl",    function() addRes("sulfur",  5)),
			button("+5 hg",    function() addRes("mercury", 5)),
		]);

		divider(box, "Active hero");
		heroLabel = makeLabel(box, "(hero)");

		row(box, [
			button("Refill MP",   function() refillMP()),
			button("Refill Mana", function() refillMana()),
			button("+1000 XP",    function() addXp(1000)),
		]);
		row(box, [
			button("+50 Pikemen", function() addCreature(Creatures.PIKEMAN, 50)),
			button("+20 Archers", function() addCreature(Creatures.ARCHER,  20)),
		]);

		divider(box, "Turn / global");
		row(box, [
			button("End turn",      function() endTurn()),
			button("Save (F5)",     function() SaveLoad.save(game)),
			button("Load (F9)",     function() SaveLoad.load(game)),
		]);

		fogCheck     = makeCheck(box, "Fog of war",  function(v) game.fogEnabled    = v);
		overlayCheck = makeCheck(box, "Debug info overlay (F1)", function(v) game.debugOverlay = v);

		row(box, [
			button("Reveal whole map", function() revealAll()),
			button("Win game",         function() winGame()),
		]);

		window.addComponent(box);
	}

	// ---- helpers ----

	static function makeLabel(parent:VBox, text:String):Label {
		var l = new Label();
		l.text = text;
		l.percentWidth = 100;
		parent.addComponent(l);
		return l;
	}

	static function divider(parent:VBox, label:String):Void {
		var l = new Label();
		l.text = "── " + label + " ──";
		l.percentWidth = 100;
		parent.addComponent(l);
	}

	static function button(text:String, onClick:Void->Void):Button {
		var b = new Button();
		b.text = text;
		b.onClick = function(_) onClick();
		return b;
	}

	static function row(parent:VBox, children:Array<haxe.ui.core.Component>):HBox {
		var h = new HBox();
		h.percentWidth = 100;
		for (c in children) h.addComponent(c);
		parent.addComponent(h);
		return h;
	}

	static function makeCheck(parent:VBox, text:String, onChange:Bool->Void):CheckBox {
		var c = new CheckBox();
		c.text = text;
		c.onChange = function(e) onChange(c.selected);
		parent.addComponent(c);
		return c;
	}

	// ---- actions ----

	function addRes(field:String, n:Int):Void {
		var r = game.gameState.currentPlayer().resources;
		switch (field) {
			case "gold":    r.gold    += n;
			case "wood":    r.wood    += n;
			case "ore":     r.ore     += n;
			case "crystal": r.crystal += n;
			case "gems":    r.gems    += n;
			case "sulfur":  r.sulfur  += n;
			case "mercury": r.mercury += n;
		}
	}

	function refillMP():Void {
		var h = game.hero;
		if (h != null) h.movementRemaining = h.maxMovement;
	}

	function refillMana():Void {
		var h = game.hero;
		if (h != null) h.mana = h.knowledge * 10;
	}

	function addXp(n:Int):Void {
		var h = game.hero;
		if (h == null) return;
		h.experience += n;
	}

	function addCreature(c:Creature, n:Int):Void {
		var h = game.hero;
		if (h == null) return;
		for (s in h.army.stacks) {
			if (s.creature.id == c.id) { s.count += n; return; }
		}
		h.army.stacks.push(new CreatureStack(c, n));
	}

	function endTurn():Void {
		if (game.gameState != null) game.gameState.turnController.endTurn();
	}

	function revealAll():Void {
		var p = game.gameState.players[0];
		for (i in 0...p.fogByMap.length) {
			var f = p.fogByMap[i];
			if (f == null) continue;
			for (j in 0...f.states.length) f.states[j] = Fog.VISIBLE;
		}
	}

	function winGame():Void {
		// Defeat all rival players: clear their heroes and towns to trigger
		// the win-condition check.
		for (p in game.gameState.players) {
			if (p.id == 0) continue;
			p.heroes = [];
			p.ownedTowns = [];
		}
	}
}
