package strategy.world;

/**
 * Greedy step-by-step movement for Phase 7. Each tick either advances
 * the active hero's animation toward the next tile or, if the hero is
 * settled, picks the next cardinal step that closes Manhattan distance
 * to moveTarget. Phase 8 replaces this with A* path consumption.
 */
class HeroMovementController {
	public static inline var TICKS_PER_TILE = 8;

	public var hero:Hero;
	public var map:AdventureMap;

	public function new(hero:Hero, map:AdventureMap) {
		this.hero = hero;
		this.map = map;
	}

	public function tick():Void {
		if (hero.moveTarget == null) return;

		// Animating between tiles?
		if (hero.animProgress < 1.0) {
			hero.animProgress += 1.0 / TICKS_PER_TILE;
			if (hero.animProgress >= 1.0) hero.animProgress = 1.0;
			return;
		}

		// Reached target.
		if (hero.x == hero.moveTarget.tx && hero.y == hero.moveTarget.ty) {
			hero.moveTarget = null;
			return;
		}

		var dx = hero.moveTarget.tx - hero.x;
		var dy = hero.moveTarget.ty - hero.y;
		var stepX = dx == 0 ? 0 : (dx > 0 ? 1 : -1);
		var stepY = dy == 0 ? 0 : (dy > 0 ? 1 : -1);

		// Greedy: bigger axis first, with the other as fallback.
		var primaryX = Std.int(Math.abs(dx)) >= Std.int(Math.abs(dy));
		var step = primaryX
			? tryStep(stepX, 0, stepY)
			: tryStep(0, stepY, stepX);
		if (step == null) {
			hero.moveTarget = null;
			return;
		}

		hero.facing = step.facing;
		var dest = map.mapTile(hero.x + step.dx, hero.y + step.dy);
		if (hero.movementRemaining < dest.movementCost || dest.movementCost == 0) {
			hero.moveTarget = null;
			return;
		}
		hero.movementRemaining -= dest.movementCost;
		hero.animFromX = hero.x;
		hero.animFromY = hero.y;
		hero.x += step.dx;
		hero.y += step.dy;
		hero.animProgress = 0.0;
	}

	function tryStep(primaryDX:Int, primaryDY:Int, fallback:Int):Null<{dx:Int, dy:Int, facing:Int}> {
		if ((primaryDX != 0 || primaryDY != 0) && passable(hero.x + primaryDX, hero.y + primaryDY)) {
			return { dx: primaryDX, dy: primaryDY, facing: facingOf(primaryDX, primaryDY) };
		}
		if (primaryDX != 0 && fallback != 0 && passable(hero.x, hero.y + fallback)) {
			return { dx: 0, dy: fallback, facing: facingOf(0, fallback) };
		}
		if (primaryDY != 0 && fallback != 0 && passable(hero.x + fallback, hero.y)) {
			return { dx: fallback, dy: 0, facing: facingOf(fallback, 0) };
		}
		return null;
	}

	inline function passable(x:Int, y:Int):Bool {
		return map.inBounds(x, y) && map.mapTile(x, y).passable;
	}

	static inline function facingOf(dx:Int, dy:Int):Int {
		if (dy < 0) return 2;       // N
		if (dy > 0) return 0;       // S
		return dx < 0 ? 1 : 3;       // W : E
	}
}
