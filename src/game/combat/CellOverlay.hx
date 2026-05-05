package game.combat;

class CellOverlay {
	public var reachable:Array<Bool>;
	public var attackableFromHere:Array<Bool>;
	public var attackableFromMove:Array<Bool>;
	public var optimalApproachCell:Array<Int>;
	public var moveCost:Array<Int>;
	public var predecessor:Array<Int>;

	public function new() {
		var n = BattleGrid.W * BattleGrid.H;
		reachable           = [for (_ in 0...n) false];
		attackableFromHere  = [for (_ in 0...n) false];
		attackableFromMove  = [for (_ in 0...n) false];
		optimalApproachCell = [for (_ in 0...n) -1];
		moveCost            = [for (_ in 0...n) -1];
		predecessor         = [for (_ in 0...n) -1];
	}

	public static function compute(unit:BattleUnit, grid:BattleGrid):CellOverlay {
		var o = new CellOverlay();
		var origin = grid.cellIndex(unit.x, unit.y);
		o.moveCost[origin] = 0;
		o.reachable[origin] = true;

		// BFS bounded by unit speed.
		var frontier:Array<Int> = [origin];
		while (frontier.length > 0) {
			var idx = frontier.shift();
			var ux = idx % BattleGrid.W;
			var uy = Std.int(idx / BattleGrid.W);
			var c = o.moveCost[idx];
			if (c >= unit.creature.speed) continue;
			for (n in BattleGrid.NEIGHBORS) {
				var nx = ux + n.dx, ny = uy + n.dy;
				if (!grid.inBounds(nx, ny)) continue;
				var ni = grid.cellIndex(nx, ny);
				if (o.moveCost[ni] != -1) continue;
				if (!grid.isPassable(nx, ny)) continue;
				o.moveCost[ni] = c + 1;
				o.predecessor[ni] = idx;
				o.reachable[ni] = true;
				frontier.push(ni);
			}
		}

		// Direct-strike attackables.
		if (unit.creature.isShooter && unit.shotsLeft > 0) {
			for (t in grid.occupants) {
				if (t == null || t.side == unit.side || !t.isAlive()) continue;
				o.attackableFromHere[grid.cellIndex(t.x, t.y)] = true;
			}
		} else {
			for (n in BattleGrid.NEIGHBORS) {
				var nx = unit.x + n.dx, ny = unit.y + n.dy;
				if (!grid.inBounds(nx, ny)) continue;
				var t = grid.unitAt(nx, ny);
				if (t != null && t.side != unit.side && t.isAlive()) {
					o.attackableFromHere[grid.cellIndex(nx, ny)] = true;
				}
			}
		}

		// Move-then-strike attackables (melee only).
		if (!unit.creature.isShooter) {
			for (t in grid.occupants) {
				if (t == null || t.side == unit.side || !t.isAlive()) continue;
				var ti = grid.cellIndex(t.x, t.y);
				if (o.attackableFromHere[ti]) continue; // already adjacent
				var bestApproach = -1;
				var bestCost = 1 << 30;
				for (n in BattleGrid.NEIGHBORS) {
					var ax = t.x + n.dx, ay = t.y + n.dy;
					if (!grid.inBounds(ax, ay)) continue;
					var ai = grid.cellIndex(ax, ay);
					if (!o.reachable[ai]) continue;
					var c = o.moveCost[ai];
					if (c < bestCost) { bestCost = c; bestApproach = ai; }
					else if (c == bestCost && ay == t.y) bestApproach = ai;
				}
				if (bestApproach != -1) {
					o.attackableFromMove[ti] = true;
					o.optimalApproachCell[ti] = bestApproach;
				}
			}
		}

		return o;
	}
}
