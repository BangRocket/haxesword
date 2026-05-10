package game.combat;

class BattleAI {
	// Move-cell scoring weights. Distance-from-ideal hurts twice as much per
	// cell as cover helps per star; threat is subtracted raw (one HP of
	// expected next-turn damage equals one point of penalty), and a ranged
	// unit gets a flat boost for cells it could fire from.
	static inline var DIST_WEIGHT  = 2;
	static inline var COVER_WEIGHT = 3;
	static inline var FIRE_POSITION_BONUS = 8;
	// Attack scoring: a kill is worth this many extra HP of "damage dealt".
	// 50 is enough to make a 5-HP finisher beat a 30-HP chip on a fresh tank.
	static inline var KILL_BONUS = 50;
	static inline var LANDING_THREAT_DIVISOR = 2;

	public static function choose(unit:BattleUnit, scene:BattleScene):BattleAction {
		var grid = scene.grid;
		var overlay = CellOverlay.compute(unit, grid);
		var threat = buildThreatMap(scene, unit);

		// 1. Score attacks as (damage dealt) - (counter taken) - (threat at
		//    landing) + (kill bonus when the target dies). Skip strikes that
		//    floor to zero.
		var bestTarget:BattleUnit = null;
		var bestScore = -(1 << 30);
		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			var ti = grid.cellIndex(t.x, t.y);
			if (!overlay.attackableFromHere[ti] && !overlay.attackableFromMove[ti]) continue;
			var path = pathForTarget(unit, overlay, grid, t);
			var f = DamageForecast.preview(MoveAndAttack(unit, path, t), scene);
			if (f.midDamage <= 0) continue;
			var counter = f.willTriggerRetaliation ? f.counterMidDamage : 0;
			var landing = (path.length > 0)
				? grid.cellIndex(path[path.length - 1].x, path[path.length - 1].y)
				: grid.cellIndex(unit.x, unit.y);
			var landingThreat = Std.int(threat[landing] / LANDING_THREAT_DIVISOR);
			var killBonus = (f.defenderHpAfterMid <= 0) ? KILL_BONUS : 0;
			var score = f.midDamage - counter - landingThreat + killBonus;
			if (score > bestScore) { bestScore = score; bestTarget = t; }
		}
		if (bestTarget != null) {
			return MoveAndAttack(unit, pathForTarget(unit, overlay, grid, bestTarget), bestTarget);
		}

		// 2. No good attack — reposition. Score reachable cells by closeness
		//    to firing distance, cover, threat, and (for ranged) whether the
		//    cell actually has a target with line-of-sight.
		var closest:BattleUnit = null;
		var closestDist = 1 << 30;
		for (t in grid.occupants) {
			if (t == null || t.side == unit.side || !t.isAlive()) continue;
			var d = Std.int(Math.abs(t.x - unit.x) + Math.abs(t.y - unit.y));
			if (d < closestDist) { closestDist = d; closest = t; }
		}
		if (closest != null) {
			var def = TacticalUnitDefs.get(unit.unitType);
			var idealDist = (def.canAttack() && def.maxRange > 1) ? def.maxRange : 1;
			var ranged = def.maxRange > 1;
			var bestCell = -1;
			var bestEval = -(1 << 30);
			for (i in 0...overlay.reachable.length) {
				if (!overlay.reachable[i]) continue;
				var cx = i % BattleGrid.W;
				var cy = Std.int(i / BattleGrid.W);
				var dist = Std.int(Math.abs(cx - closest.x) + Math.abs(cy - closest.y));
				var cover = grid.terrainAt(cx, cy).cover;
				var eval = -DIST_WEIGHT * Std.int(Math.abs(dist - idealDist))
					+ COVER_WEIGHT * cover
					- threat[i];
				if (ranged && hasFiringTargetFrom(grid, unit, cx, cy, def)) {
					eval += FIRE_POSITION_BONUS;
				}
				if (eval > bestEval) { bestEval = eval; bestCell = i; }
			}
			if (bestCell != -1 && bestCell != grid.cellIndex(unit.x, unit.y)) {
				return Move(unit, [{x: bestCell % BattleGrid.W, y: Std.int(bestCell / BattleGrid.W)}]);
			}
		}
		return Defend(unit);
	}

	/**
	 * For each cell on the grid, estimate the total HP damage `ourUnit` would
	 * eat if it stood there at the start of the enemy's next turn. Sum across
	 * all living enemies who could reach a firing position; mid-luck (4) for
	 * stable estimates. Each enemy's CellOverlay gives us their full reach
	 * including move-then-attack envelopes.
	 */
	static function buildThreatMap(scene:BattleScene, ourUnit:BattleUnit):Array<Int> {
		var grid = scene.grid;
		var n = grid.terrain.length;
		var threat = [for (_ in 0...n) 0];
		for (e in grid.occupants) {
			if (e == null || e.side == ourUnit.side || !e.isAlive()) continue;
			var ov = CellOverlay.compute(e, grid);
			for (i in 0...n) {
				if (!ov.attackRangeFromHere[i] && !ov.attackRangeAfterMove[i]) continue;
				var x = i % BattleGrid.W;
				var y = Std.int(i / BattleGrid.W);
				var d = TacticalDamageModel.calculateDamage({
					attackerType: e.unitType,
					attackerHp: e.internalHp,
					attackerAmmo: e.ammo,
					defenderType: ourUnit.unitType,
					defenderHp: ourUnit.internalHp,
					terrain: grid.terrainAt(x, y),
					luck: 4,
					defenderDefending: ourUnit.defending,
					attackerAtkMod: scene.heroAtkMod(e.side, e.unitType),
					defenderDefMod: scene.heroDefMod(ourUnit.side, ourUnit.unitType)
				});
				threat[i] += d;
			}
		}
		return threat;
	}

	/**
	 * Does an enemy with a legal weapon match-up sit at a tile within
	 * (minRange..maxRange) of (fx,fy), with line of sight from (fx,fy)?
	 * Used to bias ranged units toward cells they can actually fire from.
	 */
	static function hasFiringTargetFrom(grid:BattleGrid, unit:BattleUnit, fx:Int, fy:Int, def:TacticalUnitDef):Bool {
		for (e in grid.occupants) {
			if (e == null || e.side == unit.side || !e.isAlive()) continue;
			var d = Std.int(Math.abs(e.x - fx) + Math.abs(e.y - fy));
			if (d < def.minRange || d > def.maxRange) continue;
			if (d > 1 && !grid.hasLineOfSight(fx, fy, e.x, e.y)) continue;
			if (!WeaponTable.canTarget(unit.unitType, e.unitType, unit.ammo)) continue;
			return true;
		}
		return false;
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
