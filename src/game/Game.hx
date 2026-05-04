package game;

import engine.Engine;
import engine.gfx.AtlasLoader;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.SpriteRegistry;
import engine.level.tile.Tile;
import engine.screen.Menu;
import game.screen.TitleMenu;
import hxd.Key as HxdKey;
import hxd.Window;
import strategy.army.Army;
import strategy.army.CreatureStack;
import strategy.army.Creatures;
import strategy.combat.BattleScene;
import strategy.combat.CombatRequest;
import strategy.combat.Side;
import strategy.core.GameState;
import strategy.core.Phase;
import strategy.core.Player;
import strategy.core.Resources;
import strategy.world.AdventureMap;
import strategy.world.Hero;
import strategy.world.HeroMovementController;
import strategy.world.MapTile.TerrainType;
import strategy.world.Pathfinder;
import strategy.world.StairLink;
import strategy.world.World;

class Game extends Engine {
	public static inline var NAME = "Haxecraft";
	// Phase 10: boot directly into the BattleScene with a hardcoded test
	// CombatRequest. Phase 11 wires this up to AdventureMode encounters.
	public static inline var BOOT_INTO_COMBAT_TEST = true;

	var input = new InputHandler();

	public var menu:Menu;
	public var spriteRegistry:SpriteRegistry;

	public var gameState:GameState;
	public var world(get, never):World;
	inline function get_world():World return gameState.world;
	public var activeMapIndex:Int = 0;
	public var hero:Hero;
	public var heroMover:HeroMovementController;

	public var battle:BattleScene;

	var debugOverlay:Bool = false;
	var lastClickedTile:{ tx:Int, ty:Int, map:Int } = null;
	var camX:Int = 0;
	var camY:Int = 0;

	public static function main() {
		hxd.Res.initLocal();
		new Game();
	}

	override function init() {
		super.init();
		var window = Window.getInstance();
		window.title = NAME;

		initScreen(320, 240);

		updateDisplayScale();
		window.resize(1280, 960);

		Tile.init();

		spriteRegistry = new SpriteRegistry();
		AtlasLoader.loadManifest("atlases/ui.json",      spriteRegistry);
		AtlasLoader.loadManifest("atlases/font.json",    spriteRegistry);
		AtlasLoader.loadManifest("atlases/terrain.json", spriteRegistry);
		AtlasLoader.loadManifest("atlases/heroes.json",  spriteRegistry);
		Font.init(spriteRegistry);
		screen.spriteRegistry = spriteRegistry;

		Tile.grass.spriteId       = spriteRegistry.get("TILE_GRASS");
		Tile.terrainSheetIdx      = Tile.grass.spriteId.getSheetIndex();
		TitleMenu.titleLogoBaseId = spriteRegistry.get("TITLE_LOGO_BASE");
		Hero.bodyTL               = spriteRegistry.get("HERO_BODY_TL");
		Hero.bodyTR               = spriteRegistry.get("HERO_BODY_TR");
		Hero.bodyBL               = spriteRegistry.get("HERO_BODY_BL");
		Hero.bodyBR               = spriteRegistry.get("HERO_BODY_BR");

		Creatures.init();

		buildDemoWorld();

		if (BOOT_INTO_COMBAT_TEST) {
			battle = new BattleScene(buildTestCombatRequest());
		} else {
			setMenu(new TitleMenu());
		}
	}

	function buildTestCombatRequest():CombatRequest {
		var attacker = new Army([
			new CreatureStack(Creatures.PIKEMAN, 50),
			new CreatureStack(Creatures.ARCHER,  20),
		]);
		var defender = new Army([
			new CreatureStack(Creatures.GOBLIN, 60),
			new CreatureStack(Creatures.WOLF,   10),
		]);
		return new CombatRequest(attacker, defender, Grass);
	}

	function buildDemoWorld() {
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

		activeMapIndex = 1; // start on surface

		hero = new Hero("Test Hero", 12, 10);
		hero.mapIdx = 1;
		surface.addObject(hero);

		var human = new Player(0, "Human",  true,  new Resources({gold: 5000, wood: 10, ore: 10}));
		var ai    = new Player(1, "AI",     false, new Resources({gold: 2000}));
		human.heroes.push(hero);
		hero.owner = human.id;

		gameState = new GameState(w, [human, ai], human.id);
		heroMover = new HeroMovementController(hero, w);
	}

	static function stampPatch(map:AdventureMap, terrain:TerrainType, renderTile:Tile, x:Int, y:Int, w:Int, h:Int, cost:Int, passable:Bool):Void {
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

	public function setMenu(menu:Menu) {
		this.menu = menu;
		if (menu != null) menu.init(cast this, input);
	}

	override public function tick() {
		super.tick();
		if (!hxd.Window.getInstance().isFocused) {
			input.releaseAll();
			return;
		}

		input.updateKeys();
		input.tick();

		if (battle != null) {
			tickBattle();
			return;
		}

		if (menu != null) {
			menu.tick();
			return;
		}

		if (input.debugMap.clicked) {
			activeMapIndex = (activeMapIndex + 1) % world.maps.length;
		}

		if (input.debugInfo.clicked) {
			debugOverlay = !debugOverlay;
		}

		var phase = gameState.turnController.phase;
		var humansTurn = switch (phase) {
			case PlayerTurn(id): id == gameState.turnController.humanPlayerId;
			case _: false;
		};

		if (humansTurn) {
			if (input.leftClick.clicked) {
				handleClick();
			}
			if (input.rightClick.clicked) {
				hero.pendingPath = null;
				hero.pendingTarget = null;
			}
			if (input.endTurn.clicked) {
				gameState.turnController.endTurn();
			}
		}

		gameState.turnController.tick();
		heroMover.tick();
		world.maps[activeMapIndex].tick();
	}

	function tickBattle():Void {
		// Hover follows the mouse.
		var c = battle.pixelToCell(input.mouseX, input.mouseY);
		battle.setHover(c.x, c.y);

		if (battle.isResolved()) {
			if (input.endTurn.clicked) {
				battle = null;
				setMenu(new TitleMenu());
			}
			return;
		}

		if (input.leftClick.clicked) {
			var cc = battle.pixelToCell(input.mouseX, input.mouseY);
			battle.commitClick(cc.x, cc.y);
		}
		// W=wait, X/Space=defend (attack key), avoiding the W/D collision with adventure.
		if (HxdKey.isPressed(HxdKey.W)) battle.commitWait();
		if (HxdKey.isPressed(HxdKey.X) || HxdKey.isPressed(HxdKey.SPACE)) battle.commitDefend();

		battle.tick();
	}

	override public function renderFrame() {
		gpuRenderer.beginFrame();

		if (battle != null) {
			screen.clear(0xFF101418);
			battle.render(screen);
		} else if (menu != null) {
			menu.render(screen);
		} else {
			updateCamera();
			world.maps[activeMapIndex].renderBackground(screen, camX, camY);
			renderPathPreview();
			if (activeMapIndex == hero.mapIdx) hero.render(screen, camX, camY);
			renderDebugBanner();
			renderHeroHud();
			if (debugOverlay) renderDebugOverlay();
		}

		if (!hxd.Window.getInstance().isFocused) renderFocusNagger();

		gpuRenderer.endFrame();
	}

	function handleClick():Void {
		var t = input.screenToTile(camX, camY);
		lastClickedTile = { tx: t.tx, ty: t.ty, map: activeMapIndex };

		var dest = world.maps[activeMapIndex];
		if (!dest.inBounds(t.tx, t.ty)) return;
		if (!dest.mapTile(t.tx, t.ty).passable) return;

		// Click again on the same target → commit.
		if (hero.pendingTarget != null
			&& hero.pendingTarget.map == activeMapIndex
			&& hero.pendingTarget.x == t.tx
			&& hero.pendingTarget.y == t.ty
			&& hero.pendingPath != null && hero.pendingPath.length > 0) {
			hero.committedPath = hero.pendingPath;
			hero.pathStep = 0;
			hero.pendingPath = null;
			hero.pendingTarget = null;
			return;
		}

		// First click — compute path, render preview.
		var path = Pathfinder.find(world, hero,
			{map: hero.mapIdx, x: hero.x, y: hero.y},
			{map: activeMapIndex, x: t.tx, y: t.ty});
		if (path == null || path.length == 0) {
			hero.pendingPath = null;
			hero.pendingTarget = null;
			return;
		}
		hero.pendingPath = path;
		hero.pendingTarget = {map: activeMapIndex, x: t.tx, y: t.ty};
	}

	function updateCamera():Void {
		var m = world.maps[activeMapIndex];
		if (activeMapIndex == hero.mapIdx) {
			var targetX = Std.int(hero.pixelX()) - Std.int(screen.w / 2);
			var targetY = Std.int(hero.pixelY()) - Std.int(screen.h / 2);
			var maxX = m.w * 16 - screen.w;
			var maxY = m.h * 16 - screen.h;
			if (maxX < 0) maxX = 0;
			if (maxY < 0) maxY = 0;
			camX = targetX < 0 ? 0 : (targetX > maxX ? maxX : targetX);
			camY = targetY < 0 ? 0 : (targetY > maxY ? maxY : targetY);
		} else {
			camX = 0;
			camY = 0;
		}
	}

	function renderDebugBanner():Void {
		Font.draw('Map ${activeMapIndex + 1} / ${world.maps.length}   [Tab] cycle   [F1] debug', screen, 0, 0, Color.get(0, 555, 555, 555));
	}

	function renderHeroHud():Void {
		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);
		var cal = gameState.calendar();
		var current = gameState.currentPlayer();
		var phase = gameState.turnController.phase;
		var phaseLabel = switch (phase) {
			case PlayerTurn(id): id == gameState.turnController.humanPlayerId ? "[Enter] End Turn" : "AI thinking...";
			case NewDay: "New day...";
		};
		Font.draw('Day ${cal.day} (W${cal.week()} M${cal.month()})   ${current.name}   ${phaseLabel}',
			screen, 0, screen.h - 16, col);
		Font.draw('${hero.name}   MP ${hero.movementRemaining} / ${hero.maxMovement}   Gold ${current.resources.gold}',
			screen, 0, screen.h - 8, dim);
	}

	function renderPathPreview():Void {
		if (hero.pendingPath == null) return;
		var reachableCol = Color.get(-1, 252, 252, 252); // bright green
		var blockedCol   = Color.get(-1, 511, 511, 511); // red-orange
		for (i in 0...hero.pendingPath.length) {
			var step = hero.pendingPath[i];
			if (step.map != activeMapIndex) continue;
			var col = step.cumulativeCost <= hero.movementRemaining ? reachableCol : blockedCol;
			Font.draw(".", screen, step.x * 16 + 4 - camX, step.y * 16 + 4 - camY, col);
		}
	}

	function renderDebugOverlay():Void {
		var m = world.maps[activeMapIndex];
		var t = input.screenToTile(camX, camY);
		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);

		var lines = [
			'mouse  ${input.mouseX}, ${input.mouseY}',
			'tile   ${t.tx}, ${t.ty}',
			'mods   ${input.shift ? "S" : "."} ${input.ctrl ? "C" : "."} ${input.alt ? "A" : "."}',
			lastClickedTile == null
				? 'last   none'
				: 'last   ${lastClickedTile.tx}, ${lastClickedTile.ty} (m${lastClickedTile.map + 1})'
		];

		var hoverLine = 'hover  -';
		if (m.inBounds(t.tx, t.ty)) {
			var mt = m.mapTile(t.tx, t.ty);
			hoverLine = 'hover  ${terrainName(mt.terrain)} cost ${mt.movementCost}${mt.passable ? "" : " IMPASSABLE"}';
		}
		lines.push(hoverLine);

		var y = 12;
		for (line in lines) {
			Font.draw(line, screen, 2, y, col);
			y += 8;
		}
	}

	static function terrainName(t:strategy.world.MapTile.TerrainType):String {
		return switch (t) {
			case Grass: "Grass";
			case Dirt:  "Dirt";
			case Sand:  "Sand";
			case Snow:  "Snow";
			case Swamp: "Swamp";
			case Rough: "Rough";
			case Lava:  "Lava";
			case Water: "Water";
			case Road:  "Road";
			case Rock:  "Rock";
			case Wall:  "Wall";
			default:    "?";
		}
	}
}
