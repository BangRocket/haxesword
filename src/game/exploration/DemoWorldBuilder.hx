package game.exploration;

import engine.level.tile.Tile;
import game.combat.Army;
import game.combat.CreatureStack;
import game.combat.Creatures;
import game.core.GameState;
import game.core.Player;
import game.core.Resources;

/**
 * Procedurally builds the Phase 11–15 demo world, placing terrain patches,
 * objects, heroes, and players. Returns a bundle of objects ready for the
 * Game director to adopt.
 */
class DemoWorldBuilder {
	public static function build():{
		gameState:GameState,
		hero:Hero,
		heroMover:HeroMovementController,
		heroMovers:Map<Hero, HeroMovementController>,
		activeMapIndex:Int
	} {
		var sky      = new AdventureMap(40, 40, 0);
		var surface  = new AdventureMap(40, 40, 1);
		var deep     = new AdventureMap(40, 40, 2);

		// Visual variety: stamp a few non-grass tiles on each so the maps look distinct.
		stampPond(surface, 8, 8, 4);
		stampPatch(surface, Sand,  Tile.sand, 0, 30, 40, 1, 150, true);
		stampPatch(surface, Dirt,  Tile.dirt, 25, 18, 5, 4, 100, true);

		stampPatch(deep, Rock, Tile.rock, 0, 0,  40, 4, 0, false);
		stampPatch(deep, Rock, Tile.rock, 0, 36, 40, 4, 0, false);
		stampPatch(deep, Dirt, Tile.dirt, 18, 18, 6, 6, 100, true);

		stampPatch(sky, Sand, Tile.sand, 4,  4,  6, 6, 150, true);
		stampPatch(sky, Sand, Tile.sand, 28, 28, 6, 6, 150, true);

		// Coloring per map (uses the existing tile-render palette knobs).
		sky.grassColor = 444;
		sky.dirtColor = 333;
		sky.sandColor = 555;
		deep.grassColor = 211;
		deep.dirtColor = 222;
		deep.sandColor = 332;

		var w = new World([sky, surface, deep]);
		w.addStair(new StairLink({map: 1, x: 20, y: 20}, {map: 2, x: 20, y: 20}));
		w.addStair(new StairLink({map: 1, x: 5,  y: 5 }, {map: 0, x: 35, y: 35}));

		var activeMapIndex = 1; // start on surface

		var hero = new Hero("Test Hero", 12, 10);
		hero.mapIdx = 1;
		hero.doctrine = game.combat.Doctrine.bowmaster();
		hero.army = new Army([
			new CreatureStack(Creatures.PIKEMAN, 50),
			new CreatureStack(Creatures.ARCHER,  20),
		]);
		surface.addObject(hero);

		// Phase 11 demo: a wandering goblin stack 4 tiles east of the hero.
		// Walking onto the tile triggers combat.
		var stack = new WanderingStack(16, 10, new Army([
			new CreatureStack(Creatures.GOBLIN, 30),
			new CreatureStack(Creatures.WOLF,   5),
		]));
		surface.addObject(stack);

		// Phase 12 demo: a wood pile north of the hero, a gold mine south,
		// and a crystal cavern further out. Walking onto each one runs
		// pickup / capture and lets the hero continue on its path.
		surface.addObject(new ResourcePile(12, 7,  Wood,    5));
		surface.addObject(new ResourcePile(13, 8,  Ore,     7));
		surface.addObject(new Mine(12, 13,         Gold,    1000));
		surface.addObject(new Mine(6,  13,         Crystal, 1));

		// Phase 13 demo: a neutral Castle town just south of the hero.
		// Walking onto it captures it and opens the TownScreen.
		surface.addObject(new Town(11, 11, Faction.CASTLE, "Stonehold"));

		var human = new Player(0, "Human",  true,  new Resources({gold: 5000, wood: 10, ore: 10}));
		var ai    = new Player(1, "AI",     false, new Resources({gold: 2000}));
		human.heroes.push(hero);
		hero.owner = human.id;

		// Phase 15 demo: an AI hero on the deep map with a small army.
		var aiHero = new Hero("Brigand", 5, 5);
		aiHero.mapIdx = 2;
		aiHero.owner = ai.id;
		aiHero.doctrine = game.combat.Doctrine.frontliner();
		aiHero.army = new Army([
			new CreatureStack(Creatures.GOBLIN, 30),
			new CreatureStack(Creatures.WOLF, 5),
		]);
		deep.addObject(aiHero);
		ai.heroes.push(aiHero);

		// Place a goblin stack and a gold mine on the deep map for the AI to chase.
		deep.addObject(new WanderingStack(15, 15, new Army([
			new CreatureStack(Creatures.GOBLIN, 20),
		])));
		deep.addObject(new Mine(30, 5, Gold, 500));

		var gameState = new GameState(w, [human, ai], human.id);
		human.initFog(w);
		ai.initFog(w);
		human.applyVision();
		ai.applyVision();
		var heroMover = new HeroMovementController(hero, w, human);
		var heroMovers = new Map<Hero, HeroMovementController>();
		heroMovers.set(hero, heroMover);
		heroMovers.set(aiHero, new HeroMovementController(aiHero, w, ai));

		return {
			gameState: gameState,
			hero: hero,
			heroMover: heroMover,
			heroMovers: heroMovers,
			activeMapIndex: activeMapIndex
		};
	}

	static function stampPatch(map:AdventureMap, terrain:MapTile.TerrainType, renderTile:Tile, x:Int, y:Int, w:Int, h:Int, cost:Int, passable:Bool):Void {
		for (yy in y...(y + h)) for (xx in x...(x + w)) {
			if (map.inBounds(xx, yy)) map.stamp(xx, yy, terrain, renderTile, cost, passable);
		}
	}

	static function stampPond(map:AdventureMap, cx:Int, cy:Int, r:Int):Void {
		for (yy in (cy - r)...(cy + r + 1)) for (xx in (cx - r)...(cx + r + 1)) {
			var dx = xx - cx, dy = yy - cy;
			if (dx * dx + dy * dy <= r * r && map.inBounds(xx, yy)) {
				map.stamp(xx, yy, Water, Tile.water, 0, false);
			}
		}
	}
}
