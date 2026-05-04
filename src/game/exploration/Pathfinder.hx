package game.exploration;

import game.exploration.StairLink;
import game.exploration.StairLink.MapPos;

typedef PathStep = {
	map:Int,
	x:Int,
	y:Int,
	cost:Int,
	isStair:Bool,
	cumulativeCost:Int
};

/**
 * A* over the World graph. Single-map paths are 8-directional grid A*;
 * cross-map paths route via StairLinks automatically.
 *
 * Implementation notes:
 * - Node key packed as (map << 24) | (y << 12) | x. Caps at 256 maps,
 *   4096×4096 per map.
 * - Diagonal moves require both adjacent cardinals to be passable
 *   (no squeezing through corners).
 * - Open list is a simple sorted Array<Node> + parallel Map for
 *   re-find. Adequate for the map sizes the strategy game targets;
 *   swap to a binary heap if profiling demands it.
 * - Heuristic: octile distance × 100 within a map; 0 across maps
 *   (cross-map travel through stairs has no spatial-distance
 *   component the heuristic could safely exploit).
 */
class Pathfinder {
	static inline var CARDINAL_COST = 100;
	// Diagonal cost numerator / denominator: 141 / 100 ≈ √2.
	static inline var DIAGONAL_NUM = 141;
	static inline var DIAGONAL_DEN = 100;

	public static function find(world:World, hero:Hero, from:MapPos, to:MapPos):Null<Array<PathStep>> {
		if (!inBounds(world, from) || !inBounds(world, to)) return null;
		if (from.map == to.map && from.x == to.x && from.y == to.y) return [];

		var startKey = packKey(from.map, from.x, from.y);
		var goalKey = packKey(to.map, to.x, to.y);

		var nodes:Map<Int, Node> = new Map();
		var open:Array<Node> = [];

		var start = new Node(startKey, from.map, from.x, from.y, 0, 0, null, false, 0);
		start.f = heuristic(start, to);
		nodes.set(startKey, start);
		open.push(start);

		while (open.length > 0) {
			open.sort(byF);
			var cur = open.shift();
			cur.closed = true;
			if (cur.key == goalKey) return reconstruct(cur);

			for (n in neighbors(world, hero, cur)) {
				var nk = packKey(n.map, n.x, n.y);
				var existing = nodes.get(nk);
				var tentativeG = cur.g + n.cost;
				if (existing == null) {
					var nd = new Node(nk, n.map, n.x, n.y, tentativeG, 0, cur, n.isStair, n.cost);
					nd.f = tentativeG + heuristic(nd, to);
					nodes.set(nk, nd);
					open.push(nd);
				} else if (!existing.closed && tentativeG < existing.g) {
					existing.g = tentativeG;
					existing.f = tentativeG + heuristic(existing, to);
					existing.parent = cur;
					existing.fromStair = n.isStair;
					existing.stepCost = n.cost;
					// open-list membership is implicit; sort handles re-prioritisation
				}
			}
		}
		return null;
	}

	static inline function packKey(map:Int, x:Int, y:Int):Int {
		return (map << 24) | (y << 12) | x;
	}

	static inline function inBounds(world:World, p:MapPos):Bool {
		if (p.map < 0 || p.map >= world.maps.length) return false;
		return world.maps[p.map].inBounds(p.x, p.y);
	}

	static function byF(a:Node, b:Node):Int return a.f - b.f;

	static function heuristic(n:Node, goal:MapPos):Int {
		if (n.map != goal.map) return 0;
		var dx = n.x - goal.x;
		if (dx < 0) dx = -dx;
		var dy = n.y - goal.y;
		if (dy < 0) dy = -dy;
		// Octile distance × cardinal cost (lower bound — admissible).
		var min = dx < dy ? dx : dy;
		var max = dx > dy ? dx : dy;
		var diag = Std.int(min * DIAGONAL_NUM / DIAGONAL_DEN);
		var straight = max - min;
		return (diag + straight) * CARDINAL_COST;
	}

	static function neighbors(world:World, hero:Hero, n:Node):Array<{map:Int, x:Int, y:Int, cost:Int, isStair:Bool}> {
		var out = [];
		var map = world.maps[n.map];

		// 8-way grid moves on the same map.
		for (dy in -1...2) {
			for (dx in -1...2) {
				if (dx == 0 && dy == 0) continue;
				var nx = n.x + dx;
				var ny = n.y + dy;
				if (!map.inBounds(nx, ny)) continue;
				var t = map.mapTile(nx, ny);
				if (!t.passable || t.movementCost == 0) continue;

				var cost = t.movementCost;
				if (dx != 0 && dy != 0) {
					// Diagonal: forbid corner-cutting.
					var sideA = map.mapTile(n.x + dx, n.y);
					var sideB = map.mapTile(n.x, n.y + dy);
					if (!sideA.passable || !sideB.passable) continue;
					cost = Std.int(cost * DIAGONAL_NUM / DIAGONAL_DEN);
				}
				out.push({map: n.map, x: nx, y: ny, cost: cost, isStair: false});
			}
		}

		// Stair edge from this tile.
		var here = map.mapTile(n.x, n.y);
		if (here.stairLink != null) {
			var s = here.stairLink;
			var dest = (s.a.map == n.map && s.a.x == n.x && s.a.y == n.y) ? s.b : s.a;
			if (heroSatisfies(hero, s.requirement)) {
				var destTile = world.maps[dest.map].mapTile(dest.x, dest.y);
				if (destTile.passable && destTile.movementCost > 0) {
					out.push({map: dest.map, x: dest.x, y: dest.y, cost: s.traversalCostExtra + destTile.movementCost, isStair: true});
				}
			}
		}

		return out;
	}

	static function heroSatisfies(hero:Hero, req:Null<TraversalRequirement>):Bool {
		if (req == null) return true;
		return switch (req) {
			case NeedArtifact(id): hero.artifacts.indexOf(id) >= 0;
			case NeedHeroLevel(level): hero.level >= level;
			case NeedSpell(id): hero.spells.indexOf(id) >= 0;
		}
	}

	static function reconstruct(goal:Node):Array<PathStep> {
		var steps:Array<PathStep> = [];
		var n = goal;
		while (n.parent != null) {
			steps.unshift({
				map: n.map, x: n.x, y: n.y,
				cost: n.stepCost,
				isStair: n.fromStair,
				cumulativeCost: n.g
			});
			n = n.parent;
		}
		return steps;
	}
}

private class Node {
	public var key:Int;
	public var map:Int;
	public var x:Int;
	public var y:Int;
	public var g:Int;
	public var f:Int;
	public var parent:Node;
	public var fromStair:Bool;
	public var stepCost:Int;
	public var closed:Bool = false;

	public function new(key, map, x, y, g, f, parent, fromStair, stepCost) {
		this.key = key;
		this.map = map;
		this.x = x;
		this.y = y;
		this.g = g;
		this.f = f;
		this.parent = parent;
		this.fromStair = fromStair;
		this.stepCost = stepCost;
	}
}
