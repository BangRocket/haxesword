package strategy.combat;

class BattleAI {
	public static function choose(unit:BattleUnit, scene:BattleScene):BattleAction {
		var grid = scene.grid;
		var overlay = CellOverlay.compute(unit, grid);

		// Shooter prefers to shoot.
		if (unit.creature.isShooter && unit.shotsLeft > 0) {
			var best:BattleUnit = null;
			var bestKills = -1;
			for (t in grid.occupants) {
				if (t == null || t.side == unit.side || !t.isAlive()) continue;
				var f = DamageForecast.preview(Shoot(unit, t), scene);
				if (f.killsMid > bestKills) { bestKills = f.killsMid; best = t; }
			}
			if (best != null) return Shoot(unit, best);
		}

		// Reachable melee target with highest expected kills.
		var bestTarget:BattleUnit = null;
		var bestKills = -1;
		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			var ti = grid.cellIndex(t.x, t.y);
			if (!overlay.attackableFromMove[ti] && !overlay.attackableFromHere[ti]) continue;
			var f = DamageForecast.preview(MoveAndAttack(unit, [], t), scene);
			if (f.killsMid > bestKills) { bestKills = f.killsMid; bestTarget = t; }
		}
		if (bestTarget != null) {
			var ti = grid.cellIndex(bestTarget.x, bestTarget.y);
			var path:Array<Cell> = [];
			if (overlay.attackableFromMove[ti] && !overlay.attackableFromHere[ti]) {
				var approach = overlay.optimalApproachCell[ti];
				path = [{x: approach % BattleGrid.W, y: Std.int(approach / BattleGrid.W)}];
			}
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
}
