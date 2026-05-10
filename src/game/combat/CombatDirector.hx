package game.combat;

#if false
// Disabled in Task 1 (Hero refactor); deleted in Task 2.
import game.combat.Side;
import game.core.GameState;
import game.core.Phase;
import game.core.Player;
import game.exploration.AdventureMap;
import game.exploration.Hero;
import game.exploration.HeroMovementController;
import game.exploration.MapTile.TerrainType;
import game.exploration.WanderingStack;
import game.exploration.World;
import game.InputHandler;
import game.render.BattleRenderer;

/**
 * Owns the combat lifecycle: launching battles, ticking them while active,
 * applying results back to the world, and tracking pending level-ups.
 */
class CombatDirector {
	public var battle:BattleScene;
	public var gameWinner:Player = null;

	var activeCombatHero:Hero;
	var activeCombatStack:WanderingStack;
	var activeCombatMapIdx:Int = -1;
	var pendingLevelUps:Array<Hero> = [];

	public function new() {}

	public static function buildTestRequest():CombatRequest {
		var attacker = new Army([
			new CreatureStack(Creatures.PIKEMAN, 50),
			new CreatureStack(Creatures.ARCHER,  20),
		]);
		var defender = new Army([
			new CreatureStack(Creatures.GOBLIN, 60),
			new CreatureStack(Creatures.WOLF,   10),
		]);
		return new CombatRequest(attacker, defender, Grass);
	}

	public function launch(attackerHero:Hero, stack:WanderingStack, terrain:TerrainType, attackerIsAI:Bool, fogOfWar:Bool = false):Void {
		var req = new CombatRequest(attackerHero.army, stack.army, terrain, attackerHero, null, false, false, fogOfWar);
		battle = new BattleScene(req);
		battle.isAttackerAI = attackerIsAI;
		activeCombatHero = attackerHero;
		activeCombatStack = stack;
		activeCombatMapIdx = attackerHero.mapIdx;
	}

	/**
	 * Returns a CombatResult if the battle resolved this tick (even in boot-test
	 * mode). The caller is responsible for deciding what to do with the result.
	 */
	public function tick(input:InputHandler):Null<CombatResult> {
		if (battle == null) return null;

		battle.tickCamera(input.mouseX, input.mouseY);
		var c = battle.pixelToCell(input.mouseX, input.mouseY);
		battle.setHover(c.x, c.y);

		// Chrome End Turn / Dismiss button shares semantics with the E key:
		// while resolved it dismisses the battle; otherwise it ends the side
		// turn. We capture the click here and route through the same paths.
		var endTurnButtonClicked = input.leftClick.clicked
			&& BattleRenderer.hitTestEndTurnButton(battle, input.mouseX, input.mouseY);

		if (battle.isResolved()) {
			var autoDismiss = battle.isAttackerAI;
			if (autoDismiss || input.endTurn.clicked || endTurnButtonClicked) {
				// Sync mana spent during combat back to the heroes.
				if (battle.attackerHero != null) battle.attackerHero.mana = battle.attackerMana;
				if (battle.defenderHero != null) battle.defenderHero.mana = battle.defenderMana;
				var result = battle.buildResult();
				battle = null;
				return result;
			}
		}

		if (input.rightClick.clicked) {
			battle.cancelPreview();
		}

		if (input.leftClick.clicked && !endTurnButtonClicked) {
			var menuIdx = BattleRenderer.hitTestActionMenu(battle, input.mouseX, input.mouseY);
			if (menuIdx >= 0) {
				battle.pickActionMenu(menuIdx);
			} else {
				var cc = battle.pixelToCell(input.mouseX, input.mouseY);
				battle.commitClick(cc.x, cc.y);
			}
		}
		if (input.combatSpell.clicked)   battle.toggleSpellMode();
		if (input.combatEndTurn.clicked || endTurnButtonClicked) battle.endSideTurn();

		battle.tick();
		return null;
	}

	/**
	 * Applies a combat result to the world. Returns the log string for HUD display.
	 */
	public function applyResult(result:CombatResult, world:World, players:Array<Player>, heroMovers:Map<Hero, HeroMovementController>):String {
		var map = world.maps[activeCombatMapIdx];
		// Always sync surviving armies back to their owners.
		activeCombatHero.army = result.attackerSurvivors;
		activeCombatStack.army = result.defenderSurvivors;

		var log:String;
		if (result.winner == Attacker) {
			// Wandering stack is removed.
			for (i in 1...map.objects.length) {
				if (map.objects[i] == activeCombatStack) {
					map.objects[i] = null;
					map.mapTile(activeCombatStack.x, activeCombatStack.y).objectId = 0;
					break;
				}
			}
			log = '${activeCombatHero.name} wins! +${result.attackerXp} XP. Survivors: ${stackSummary(result.attackerSurvivors)}';
			activeCombatHero.experience += result.attackerXp;
			var preLevel = activeCombatHero.level;
			checkLevelUp(activeCombatHero, players);
			if (activeCombatHero.level > preLevel) log += '  LVL UP! lvl ${activeCombatHero.level}';
			// Hero with empty army is a corner case (Phase 13 sends them to tavern).
			if (result.attackerSurvivors.stacks.length == 0) {
				removeHeroFromMap(activeCombatHero, map, players, heroMovers);
				log += " (army empty - hero retreats)";
			}
		} else {
			// Hero defeated: remove from map.
			removeHeroFromMap(activeCombatHero, map, players, heroMovers);
			log = '${activeCombatHero.name} defeated by ${stackSummary(result.defenderSurvivors)}';
		}

		trace('[combat] ' + log);
		activeCombatHero = null;
		activeCombatStack = null;
		activeCombatMapIdx = -1;
		return log;
	}

	public function checkLevelUp(h:Hero, players:Array<Player>):Void {
		while (h.experience >= h.level * 1000) {
			h.experience -= h.level * 1000;
			h.level++;
			var owner = playerById(h.owner, players);
			if (owner != null && owner.isHuman) {
				pendingLevelUps.push(h);
			} else {
				switch (h.level % 4) {
					case 0: h.attack++;
					case 1: h.defense++;
					case 2: h.spellPower++;
					case 3: h.knowledge++;
				}
			}
		}
	}

	public function dequeueLevelUp():Null<Hero> {
		if (pendingLevelUps.length == 0) return null;
		return pendingLevelUps.shift();
	}

	public function hasPendingLevelUps():Bool {
		return pendingLevelUps.length > 0;
	}

	public function checkWinCondition(players:Array<Player>):Void {
		if (gameWinner != null) return;
		var alive = [];
		for (p in players) {
			if (p.heroes.length > 0 || p.ownedTowns.length > 0) alive.push(p);
		}
		if (alive.length == 1) gameWinner = alive[0];
	}

	function removeHeroFromMap(h:Hero, map:AdventureMap, players:Array<Player>, heroMovers:Map<Hero, HeroMovementController>):Void {
		for (i in 1...map.objects.length) {
			if (map.objects[i] == h) {
				map.objects[i] = null;
				map.mapTile(h.x, h.y).objectId = 0;
				break;
			}
		}
		// Also remove from owning player's hero list so win condition fires.
		var owner = playerById(h.owner, players);
		if (owner != null) owner.heroes.remove(h);
		heroMovers.remove(h);
		checkWinCondition(players);
	}

	static function stackSummary(army:Army):String {
		if (army.stacks.length == 0) return "—";
		var parts = [];
		for (s in army.stacks) parts.push('${s.count} ${s.creature.name}');
		return parts.join(", ");
	}

	static function playerById(id:Int, players:Array<Player>):Player {
		for (p in players) if (p.id == id) return p;
		return null;
	}
}
#end

