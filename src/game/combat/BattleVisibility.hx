package game.combat;

/**
 * Per-side tile visibility for cosmetic battle FoW.
 *
 * `tileVisible[idx]` is true if any friendly alive unit on `side` has the
 * cell within its effective vision radius (Manhattan). When `scene.fogOfWar`
 * is false, every tile is visible — we still allocate the mask so callers
 * can be branchless.
 *
 * Unit visibility is intentionally NOT modeled: the player always sees every
 * alive unit. The mask is purely a render dim, not a gameplay filter.
 */
class BattleVisibility {
	public var tileVisible:Array<Bool>;

	function new() {
		var n = BattleGrid.W * BattleGrid.H;
		tileVisible = [for (_ in 0...n) false];
	}

	public inline function isTileVisible(x:Int, y:Int):Bool {
		if (x < 0 || y < 0 || x >= BattleGrid.W || y >= BattleGrid.H) return false;
		return tileVisible[x + y * BattleGrid.W];
	}

	public static function compute(scene:BattleScene, side:Side):BattleVisibility {
		var v = new BattleVisibility();
		var grid = scene.grid;
		var n = grid.terrain.length;

		if (!scene.fogOfWar) {
			for (i in 0...n) v.tileVisible[i] = true;
			return v;
		}

		for (u in scene.units) {
			if (u.side != side || !u.isAlive()) continue;
			var range = effectiveVision(u, scene);
			for (dy in -range...range + 1) {
				var rowRange = range - (dy < 0 ? -dy : dy);
				for (dx in -rowRange...rowRange + 1) {
					var x = u.x + dx;
					var y = u.y + dy;
					if (!grid.inBounds(x, y)) continue;
					v.tileVisible[grid.cellIndex(x, y)] = true;
				}
			}
		}

		return v;
	}

	static function effectiveVision(u:BattleUnit, scene:BattleScene):Int {
		var def = TacticalUnitDefs.get(u.unitType);
		var v = def.vision;
		// Foot-class units on high ground get +3 vision per elevation step.
		// Replaces the old AW mountain-name check now that elevation is its
		// own axis (orthogonal to terrain type).
		var elev = scene.grid.elevationAt(u.x, u.y);
		if (elev > 0 && (def.movementType == Foot || def.movementType == Boot)) v += 3 * elev;
		// Rain dampens all vision by 1 (min 1).
		if (scene.grid.weather == Rain) v -= 1;
		if (v < 1) v = 1;
		return v;
	}
}
