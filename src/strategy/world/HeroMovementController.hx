package strategy.world;

/**
 * Consumes Hero.committedPath one step at a time. Each step is animated
 * over TICKS_PER_TILE ticks of cosmetic interpolation between
 * (animFromX, animFromY) and (x, y). Stair steps update Hero.mapIdx
 * synchronously when the step starts.
 */
class HeroMovementController {
	public static inline var TICKS_PER_TILE = 8;

	public var hero:Hero;
	public var world:World;

	public function new(hero:Hero, world:World) {
		this.hero = hero;
		this.world = world;
	}

	public function tick():Void {
		if (hero.committedPath == null) return;

		// Animating between tiles?
		if (hero.animProgress < 1.0) {
			hero.animProgress += 1.0 / TICKS_PER_TILE;
			if (hero.animProgress >= 1.0) hero.animProgress = 1.0;
			return;
		}

		// Reached the end?
		if (hero.pathStep >= hero.committedPath.length) {
			hero.committedPath = null;
			hero.pathStep = 0;
			return;
		}

		var next = hero.committedPath[hero.pathStep];
		if (hero.movementRemaining < next.cost) {
			// Out of MP; carry remaining path forward as the new pending preview.
			hero.pendingPath = hero.committedPath.slice(hero.pathStep);
			if (hero.pendingPath.length > 0) {
				var last = hero.pendingPath[hero.pendingPath.length - 1];
				hero.pendingTarget = { map: last.map, x: last.x, y: last.y };
			}
			hero.committedPath = null;
			hero.pathStep = 0;
			return;
		}

		hero.movementRemaining -= next.cost;
		hero.facing = facingOf(next.x - hero.x, next.y - hero.y);
		hero.animFromX = hero.x;
		hero.animFromY = hero.y;
		hero.x = next.x;
		hero.y = next.y;
		hero.mapIdx = next.map;
		hero.animProgress = 0.0;
		hero.pathStep++;
	}

	static inline function facingOf(dx:Int, dy:Int):Int {
		if (dy < 0) return 2;       // N
		if (dy > 0) return 0;       // S
		return dx < 0 ? 1 : 3;       // W : E
	}
}
