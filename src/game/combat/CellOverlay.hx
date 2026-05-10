package game.combat;

class CellOverlay {
	public var reachable:Array<Bool>;
	public var attackRangeFromHere:Array<Bool>;
	public var attackRangeAfterMove:Array<Bool>;
	public var attackableFromHere:Array<Bool>;
	public var attackableFromMove:Array<Bool>;
	public var optimalApproachCell:Array<Int>;
	public var moveCost:Array<Int>;
	public var predecessor:Array<Int>;

	public function new() {
		var n = BattleGrid.W * BattleGrid.H;
		reachable           = [for (_ in 0...n) false];
		attackRangeFromHere = [for (_ in 0...n) false];
		attackRangeAfterMove = [for (_ in 0...n) false];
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

		// Dijkstra over the tactical grid. Variable per-tile costs (woods=2/3
		// for treads/tires, mountain impassable for vehicles, etc.) demand
		// path relaxation, so the original BFS is upgraded to a min-pick loop.
		var def = TacticalUnitDefs.get(unit.unitType);
		var unitMove = def.move;
		var mt = def.movementType;
		var n = grid.terrain.length;
		var visited = [for (_ in 0...n) false];
		while (true) {
			var bestIdx = -1, bestCost = 1 << 30;
			for (i in 0...n) {
				if (visited[i] || o.moveCost[i] < 0) continue;
				if (o.moveCost[i] < bestCost) { bestCost = o.moveCost[i]; bestIdx = i; }
			}
			if (bestIdx < 0 || bestCost >= unitMove) break;
			visited[bestIdx] = true;
			var ux = bestIdx % BattleGrid.W;
			var uy = Std.int(bestIdx / BattleGrid.W);
			for (nb in BattleGrid.NEIGHBORS) {
				var nx = ux + nb.dx, ny = uy + nb.dy;
				if (!grid.inBounds(nx, ny)) continue;
				var ni = grid.cellIndex(nx, ny);
				if (visited[ni]) continue;
				if (!grid.canPathThrough(nx, ny, mt, unit.side)) continue;
				var step = grid.moveCostFor(nx, ny, mt);
				if (step <= 0) continue;
				var newCost = bestCost + step;
				if (newCost > unitMove) continue;
				if (o.moveCost[ni] == -1 || newCost < o.moveCost[ni]) {
					o.moveCost[ni] = newCost;
					o.predecessor[ni] = bestIdx;
					// Allies block landing but not transit (canPathThrough
					// already filtered enemies out).
					o.reachable[ni] = grid.occupants[ni] == null;
				}
			}
		}

		for (idx in 0...o.attackRangeFromHere.length) {
			var x = idx % BattleGrid.W;
			var y = Std.int(idx / BattleGrid.W);
			var distance = Std.int(Math.abs(x - unit.x) + Math.abs(y - unit.y));
			if (!TacticalDamageModel.inRange(unit.unitType, distance)) continue;
			if (distance > 1 && !grid.hasLineOfSight(unit.x, unit.y, x, y)) continue;
			o.attackRangeFromHere[idx] = true;
		}

		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			var ti = grid.cellIndex(t.x, t.y);
			if (canAttackFrom(unit, t, unit.x, unit.y, false, grid)) {
				o.attackableFromHere[ti] = true;
			}
		}

		// Move-then-strike attackables. Indirect units are deliberately excluded.
		if (TacticalDamageModel.canAttackAfterMove(unit.unitType)) {
			for (ai in 0...o.reachable.length) {
				if (!o.reachable[ai]) continue;
				var ax = ai % BattleGrid.W;
				var ay = Std.int(ai / BattleGrid.W);
				for (idx in 0...o.attackRangeAfterMove.length) {
					var x = idx % BattleGrid.W;
					var y = Std.int(idx / BattleGrid.W);
					var distance = Std.int(Math.abs(x - ax) + Math.abs(y - ay));
					if (TacticalDamageModel.inRange(unit.unitType, distance)) {
						o.attackRangeAfterMove[idx] = true;
					}
				}
			}

			for (t in grid.occupants) {
				if (t == null || t.side == unit.side || !t.isAlive()) continue;
				var ti = grid.cellIndex(t.x, t.y);
				if (o.attackableFromHere[ti]) continue; // already adjacent
				var bestApproach = -1;
				var bestCost = 1 << 30;
				for (ai in 0...o.reachable.length) {
					if (!o.reachable[ai]) continue;
					var ax = ai % BattleGrid.W;
					var ay = Std.int(ai / BattleGrid.W);
					if (!canAttackFrom(unit, t, ax, ay, true, grid)) continue;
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


	static function canAttackFrom(unit:BattleUnit, target:BattleUnit, fromX:Int, fromY:Int, moved:Bool, grid:BattleGrid):Bool {
		if (moved && !TacticalDamageModel.canAttackAfterMove(unit.unitType)) return false;
		var distance = Std.int(Math.abs(target.x - fromX) + Math.abs(target.y - fromY));
		if (!TacticalDamageModel.inRange(unit.unitType, distance)) return false;
		if (!WeaponTable.canTarget(unit.unitType, target.unitType, unit.ammo)) return false;
		if (distance > 1 && !grid.hasLineOfSight(fromX, fromY, target.x, target.y)) return false;
		return true;
	}
}
