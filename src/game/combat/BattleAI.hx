package game.combat;

class BattleAI {
	public static function choose(unit:BattleUnit, scene:BattleScene):BattleAction {
		var grid = scene.grid;
		var overlay = CellOverlay.compute(unit, grid);

		// Attack the reachable target with the highest expected HP damage.
		var bestTarget:BattleUnit = null;
		var bestDamage = -1;
		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			var ti = grid.cellIndex(t.x, t.y);
			if (!overlay.attackableFromMove[ti] && !overlay.attackableFromHere[ti]) continue;
			var path = pathForTarget(unit, overlay, grid, t);
			var f = DamageForecast.preview(MoveAndAttack(unit, path, t), scene);
			if (f.midDamage > bestDamage) { bestDamage = f.midDamage; bestTarget = t; }
		}
		if (bestTarget != null) {
			var path = pathForTarget(unit, overlay, grid, bestTarget);
			return MoveAndAttack(unit, path, bestTarget);
		}

		// Walk one tick toward closest enemy.
		var closest:BattleUnit = null;
		var closestDist = 1 << 30;
		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			var d = Std.int(Math.abs(t.x - unit.x) + Math.abs(t.y - unit.y));
			if (d < closestDist) { closestDist = d; closest = t; }
		}
		if (closest != null) {
			var bestCell = -1;
			var bestDist = 1 << 30;
			for (i in 0...overlay.reachable.length) {
				if (!overlay.reachable[i]) continue;
				var cx = i % BattleGrid.W;
				var cy = Std.int(i / BattleGrid.W);
				var d = Std.int(Math.abs(cx - closest.x) + Math.abs(cy - closest.y));
				if (d < bestDist) { bestDist = d; bestCell = i; }
			}
			if (bestCell != -1 && bestCell != grid.cellIndex(unit.x, unit.y)) {
				return Move(unit, [{x: bestCell % BattleGrid.W, y: Std.int(bestCell / BattleGrid.W)}]);
			}
		}
		return Defend(unit);
	}

	static function pathForTarget(unit:BattleUnit, overlay:CellOverlay, grid:BattleGrid, target:BattleUnit):Array<Cell> {
		var ti = grid.cellIndex(target.x, target.y);
		if (!overlay.attackableFromMove[ti] || overlay.attackableFromHere[ti]) return [];
		var approach = overlay.optimalApproachCell[ti];
		return pathTo(overlay, approach);
	}

	static function pathTo(overlay:CellOverlay, target:Int):Array<Cell> {
		var path:Array<Cell> = [];
		var idx = target;
		while (idx >= 0) {
			var prev = overlay.predecessor[idx];
			if (prev < 0) break;
			path.unshift({x: idx % BattleGrid.W, y: Std.int(idx / BattleGrid.W)});
			idx = prev;
		}
		return path;
	}
}
