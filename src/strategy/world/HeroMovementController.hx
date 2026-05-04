package strategy.world;

import strategy.core.Player;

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
	public var owner:Player; // who's accruing pickups / captures

	// Set when the hero halts because the next step would land on a hostile
	// MapObject (currently only WanderingStack). Game.hx polls and launches
	// combat, then clears the field.
	public var pendingCombatStack:WanderingStack = null;
	// Set when the hero halts adjacent to a Town tile they own (or just
	// captured). Game.hx polls and opens the TownScreen.
	public var pendingTownVisit:Town = null;
	// Last interaction message (pickup / capture) for the HUD log.
	public var lastInteractionLog:String = "";

	public function new(hero:Hero, world:World, owner:Player) {
		this.hero = hero;
		this.world = world;
		this.owner = owner;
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

		// Inspect the next tile's object before stepping onto it.
		var destMap = world.maps[next.map];
		var destTile = destMap.mapTile(next.x, next.y);
		if (destTile.objectId > 0) {
			var obj = destMap.objects[destTile.objectId];
			if (Std.isOfType(obj, WanderingStack)) {
				pendingCombatStack = cast obj;
				hero.committedPath = null;
				hero.pathStep = 0;
				return;
			}
			if (Std.isOfType(obj, Town)) {
				var town:Town = cast obj;
				if (town.owner != owner.id && town.owner < 0) {
					// Capture an unclaimed town.
					town.owner = owner.id;
					if (owner.ownedTowns.indexOf(town) == -1) owner.ownedTowns.push(town);
					lastInteractionLog = 'Captured ${town.name} (${Faction.name(town.faction)})';
				}
				if (town.owner == owner.id) {
					town.visitingHero = hero;
					pendingTownVisit = town;
					hero.committedPath = null;
					hero.pathStep = 0;
					return;
				}
				// Enemy town — Phase 14+ siege. For now, just halt.
				hero.committedPath = null;
				hero.pathStep = 0;
				return;
			}
			if (Std.isOfType(obj, ResourcePile)) {
				var pile:ResourcePile = cast obj;
				owner.resources.addAmount(pile.kind, pile.amount);
				lastInteractionLog = '+${pile.amount} ${pile.kind.shortName()}';
				destMap.objects[destTile.objectId] = null;
				destTile.objectId = 0;
				// fall through to stepping
			} else if (Std.isOfType(obj, Mine)) {
				var mine:Mine = cast obj;
				if (mine.owner != owner.id) {
					if (mine.owner < 0) {
						// Unclaimed: capture immediately.
					} else {
						// Stripping a rival's mine: remove from old owner.
						// Phase 12 has only one human; multi-player capture lands later.
					}
					mine.owner = owner.id;
					if (owner.ownedMines.indexOf(mine) == -1) owner.ownedMines.push(mine);
					owner.recomputeDailyIncome();
					lastInteractionLog = 'Captured ${mine.kind.shortName()} mine (+${mine.dailyYield}/day)';
				}
				// fall through to stepping
			}
		}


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
