package game.exploration;

import game.core.Player;
import game.exploration.Fog;
import game.exploration.Hero;
import game.exploration.MapObject;
import game.exploration.Mine;
import game.exploration.Pathfinder;
import game.exploration.ResourceKind;
import game.exploration.ResourcePile;
import game.exploration.Town;
import game.exploration.WanderingStack;
import game.exploration.World;

/**
 * Phase 15a minimum viable strategy AI: each AI hero greedy-picks the
 * highest-value reachable goal on its current map and paths there.
 * Threat penalties, multi-map planning, and town build orders land
 * with Phase 15b+.
 */
class StrategyAI {
	public static function planHero(hero:Hero, player:Player, world:World):Void {
		var map = world.maps[hero.mapIdx];
		var fog = player.fogByMap[hero.mapIdx];
		var bestGoal:MapObject = null;
		var bestScore = 0.0;
		for (i in 1...map.objects.length) {
			var o = map.objects[i];
			if (o == null) continue;
			if (o == hero) continue;
			if (fog != null && fog.get(o.x, o.y) == Fog.UNSEEN) continue;
			var gain = goalGain(o, player);
			if (gain <= 0) continue;
			var d = Std.int(Math.abs(o.x - hero.x) + Math.abs(o.y - hero.y));
			var score = gain / (1 + d);
			if (score > bestScore) {
				bestScore = score;
				bestGoal = o;
			}
		}
		if (bestGoal == null) {
			hero.committedPath = null;
			hero.pathStep = 0;
			return;
		}
		var path = Pathfinder.find(world, hero,
			{map: hero.mapIdx, x: hero.x, y: hero.y},
			{map: hero.mapIdx, x: bestGoal.x, y: bestGoal.y});
		if (path == null || path.length == 0) {
			hero.committedPath = null;
			hero.pathStep = 0;
			return;
		}
		hero.committedPath = path;
		hero.pathStep = 0;
	}

	static function goalGain(o:MapObject, player:Player):Float {
		if (Std.isOfType(o, ResourcePile)) {
			var p:ResourcePile = cast o;
			return p.amount * resourceValue(p.kind);
		}
		if (Std.isOfType(o, Mine)) {
			var m:Mine = cast o;
			if (m.owner == player.id) return 0;
			return m.dailyYield * 7 * resourceValue(m.kind);
		}
		if (Std.isOfType(o, Town)) {
			var t:Town = cast o;
			if (t.owner == player.id) return 0;
			return 5000.0;
		}
		if (Std.isOfType(o, WanderingStack)) {
			return 100.0; // worth chasing if nothing better is nearby
		}
		return 0;
	}

	static inline function resourceValue(kind:ResourceKind):Float {
		return switch (kind) {
			case Gold:    1.0;
			case Wood:    100.0;
			case Ore:     100.0;
			case Crystal: 250.0;
			case Gems:    250.0;
			case Sulfur:  250.0;
			case Mercury: 250.0;
		};
	}
}
