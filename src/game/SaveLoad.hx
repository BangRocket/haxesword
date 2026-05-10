package game;

import haxe.Serializer;
import haxe.Unserializer;
import game.exploration.HeroMovementController;

/**
 * Phase 16: snapshot the GameState (and any active BattleScene) to disk
 * via Haxe's serializer. On load, re-link the per-hero movement
 * controllers (which we don't serialize because Map<Hero, _> doesn't
 * round-trip cleanly).
 *
 * Limitation: serialized creature references re-instantiate as new
 * Creature objects rather than reusing the Creatures.* singletons, so
 * identity-based stack merging in TownScreen will create duplicate
 * stacks until you reload twice. Phase 17 polish: rewrite stack merge
 * to compare creature.id.
 */
class SaveLoad {
	public static inline var SLOT1 = "save_slot_1.dat";

	public static function save(g:Game):Void {
		#if sys
		var snap = {
			gameState:      g.gameState,
			battle:         g.combatDirector.battle,
			activeMapIndex: g.activeMapIndex,
			heroId:         g.hero.name,
		};
		var s = Serializer.run(snap);
		try {
			sys.io.File.saveContent(SLOT1, s);
			trace('[save] wrote ${s.length} bytes to ${SLOT1}');
		} catch (e:Dynamic) {
			trace('[save] error: $e');
		}
		#else
		trace('[save] platform has no sys.io — skipped');
		#end
	}

	public static function load(g:Game):Void {
		#if sys
		if (!sys.FileSystem.exists(SLOT1)) {
			trace('[load] no save file at ${SLOT1}');
			return;
		}
		try {
			var s = sys.io.File.getContent(SLOT1);
			var snap:Dynamic = Unserializer.run(s);
			g.gameState      = snap.gameState;
			g.combatDirector.battle = snap.battle;
			g.activeMapIndex = snap.activeMapIndex;

			// Re-find the active human hero by name and rebuild movers.
			var human = g.gameState.players[0];
			for (h in human.heroes) if (h.name == snap.heroId) { g.hero = h; break; }
			if (g.hero == null && human.heroes.length > 0) g.hero = human.heroes[0];

			g.heroMovers = new Map();
			for (p in g.gameState.players) {
				for (h in p.heroes) {
					g.heroMovers.set(h, new HeroMovementController(h, g.world, p));
				}
			}
			g.heroMover = g.hero != null ? g.heroMovers.get(g.hero) : null;
			trace('[load] restored game state');
		} catch (e:Dynamic) {
			trace('[load] error: $e');
		}
		#else
		trace('[load] platform has no sys.io — skipped');
		#end
	}
}
