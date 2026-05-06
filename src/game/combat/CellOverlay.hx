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

		// BFS bounded by tactical movement points. Terrain-specific costs route
		// through TerrainProfile later; current battle cells cost 1.
		var frontier:Array<Int> = [origin];
		var unitMove = TacticalUnitDefs.get(unit.unitType).move;
		while (frontier.length > 0) {
			var idx = frontier.shift();
			var ux = idx % BattleGrid.W;
			var uy = Std.int(idx / BattleGrid.W);
			var c = o.moveCost[idx];
			if (c >= unitMove) continue;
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

		for (idx in 0...o.attackRangeFromHere.length) {
			var x = idx % BattleGrid.W;
			var y = Std.int(idx / BattleGrid.W);
			var distance = Std.int(Math.abs(x - unit.x) + Math.abs(y - unit.y));
			if (TacticalDamageModel.inRange(unit.unitType, distance)) {
				o.attackRangeFromHere[idx] = true;
			}
		}

		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			var ti = grid.cellIndex(t.x, t.y);
			if (canAttackFrom(unit, t, unit.x, unit.y, false)) {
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
					if (!canAttackFrom(unit, t, ax, ay, true)) continue;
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

	static function canAttackFrom(unit:BattleUnit, target:BattleUnit, fromX:Int, fromY:Int, moved:Bool):Bool {
		if (moved && !TacticalDamageModel.canAttackAfterMove(unit.unitType)) return false;
		var distance = Std.int(Math.abs(target.x - fromX) + Math.abs(target.y - fromY));
		return TacticalDamageModel.inRange(unit.unitType, distance)
			&& WeaponTable.canTarget(unit.unitType, target.unitType, unit.ammo);
	}
}
