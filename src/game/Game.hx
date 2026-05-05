package game;

import engine.Engine;
import engine.gfx.AtlasLoader;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.SpriteRegistry;
import engine.level.tile.Tile;
import engine.screen.Menu;
import game.exploration.Fog;
import game.render.BattleRenderer;
import game.render.MapObjectRenderer;
import game.render.MovementArrowRenderer;
import game.screen.HaxeUiDebugMenu;
import game.screen.LevelUpScreen;
import game.screen.TitleMenu;
import game.screen.TownScreen;
import hxd.Key as HxdKey;
import hxd.Window;
import game.exploration.StrategyAI;
import game.combat.Army;
import game.combat.CreatureStack;
import game.combat.Creatures;
import game.combat.BattleScene;
import game.combat.CombatRequest;
import game.combat.CombatResult;
import game.combat.Side;
import game.core.GameState;
import game.core.Phase;
import game.core.Player;
import game.core.Resources;
import game.exploration.AdventureMap;
import game.exploration.Hero;
import game.exploration.HeroMovementController;
import game.exploration.MapTile.TerrainType;
import game.exploration.Mine;
import game.exploration.Pathfinder;
import game.exploration.ResourceKind;
import game.exploration.ResourcePile;
import game.exploration.StairLink;
import game.exploration.Town;
import game.exploration.WanderingStack;
import game.exploration.World;
import game.level.tile.TerrainPalette;
import game.level.tile.TerrainSprites;

class Game extends Engine {
	public static inline var NAME = "Haxecraft";
	// Flip true to boot straight into the Phase 10 hardcoded CombatRequest
	// for combat balance work; default path is Phase 11 adventure → encounter.
	public static inline var BOOT_INTO_COMBAT_TEST = false;

	var input = new InputHandler();

	public var menu:Menu;
	public var spriteRegistry:SpriteRegistry;

	public var gameState:GameState;
	public var world(get, never):World;
	inline function get_world():World return gameState.world;
	public var activeMapIndex:Int = 0;
	public var hero:Hero;
	public var heroMover:HeroMovementController;
	public var heroMovers:Map<Hero, HeroMovementController> = new Map();
	var aiTurnPlanned:Bool = false;

	public var battle:BattleScene;
	// Combat context: who initiated, against what stack, on what map. Used
	// when applying CombatResult after the battle resolves.
	var activeCombatHero:Hero;
	var activeCombatStack:WanderingStack;
	var activeCombatMapIdx:Int = -1;
	var lastCombatLog:String = "";
	var gameWinner:Player = null;
	var pendingLevelUps:Array<Hero> = [];

	public var debugOverlay:Bool = false;
	public var fogEnabled:Bool = true;
	var debugMenu:HaxeUiDebugMenu;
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

		TerrainSprites.init(spriteRegistry);
		Tile.grass.spriteId       = TerrainSprites.TILE_GRASS;
		TitleMenu.titleLogoBaseId = spriteRegistry.get("TITLE_LOGO_BASE");
		MapObjectRenderer.heroBodyTL = spriteRegistry.get("HERO_BODY_TL");
		MapObjectRenderer.heroBodyTR = spriteRegistry.get("HERO_BODY_TR");
		MapObjectRenderer.heroBodyBL = spriteRegistry.get("HERO_BODY_BL");
		MapObjectRenderer.heroBodyBR = spriteRegistry.get("HERO_BODY_BR");

		Creatures.init();

		buildDemoWorld();

		// HaxeUI debug panel — toggled with F10. Pass our 2d scene as the
		// root so the Heaps backend can resolve scene/camera lookups.
		haxe.ui.Toolkit.theme = "dark";
		haxe.ui.Toolkit.init({ root: s2d });
		debugMenu = new HaxeUiDebugMenu(this);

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
		surface.addObject(new Town(11, 11, game.exploration.Faction.CASTLE, "Stonehold"));

		var human = new Player(0, "Human",  true,  new Resources({gold: 5000, wood: 10, ore: 10}));
		var ai    = new Player(1, "AI",     false, new Resources({gold: 2000}));
		human.heroes.push(hero);
		hero.owner = human.id;

		// Phase 15 demo: an AI hero on the deep map with a small army.
		var aiHero = new Hero("Brigand", 5, 5);
		aiHero.mapIdx = 2;
		aiHero.owner = ai.id;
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

		gameState = new GameState(w, [human, ai], human.id);
		human.initFog(w);
		ai.initFog(w);
		human.applyVision();
		ai.applyVision();
		heroMover = new HeroMovementController(hero, w, human);
		heroMovers.set(hero, heroMover);
		heroMovers.set(aiHero, new HeroMovementController(aiHero, w, ai));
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

		if (gameWinner != null) {
			return;
		}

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
		if (input.debugFog.clicked) {
			fogEnabled = !fogEnabled;
		}
		if (input.debugMenu.clicked) {
			debugMenu.toggle();
		}
		if (debugMenu != null && debugMenu.visible) debugMenu.refresh();
		if (input.save.clicked) SaveLoad.save(this);
		if (input.load.clicked) SaveLoad.load(this);

		var phase = gameState.turnController.phase;
		var humanId = gameState.turnController.humanPlayerId;
		var humansTurn = switch (phase) {
			case PlayerTurn(id): id == humanId;
			case _: false;
		};

		if (humansTurn) {
			aiTurnPlanned = false;
			// Suppress world clicks while the debug panel is visible so
			// button clicks don't pierce through to the map.
			if (debugMenu == null || !debugMenu.visible) {
				if (input.leftClick.clicked) {
					handleClick();
				}
				if (input.rightClick.clicked) {
					hero.pendingPath = null;
					hero.pendingTarget = null;
				}
			}
			if (input.endTurn.clicked) {
				gameState.turnController.endTurn();
			}
		} else {
			// Phase 15: plan once at the start of an AI turn.
			switch (phase) {
				case PlayerTurn(id):
					if (!aiTurnPlanned && id != humanId) {
						var aiPlayer = playerById(id);
						if (aiPlayer != null) {
							aiPlayer.applyVision();
							for (h in aiPlayer.heroes) StrategyAI.planHero(h, aiPlayer, world);
						}
						aiTurnPlanned = true;
					}
				default:
			}
		}

		gameState.turnController.tick();
		// Tick all heroes' movement controllers.
		for (h in heroMovers.keys()) heroMovers.get(h).tick();
		// Vision: human always reveals; the active AI was already revealed at plan time.
		gameState.players[0].applyVision();
		world.maps[activeMapIndex].tick();

		// Process pending combat / town interactions for any hero that halted.
		for (h in heroMovers.keys()) {
			var mover = heroMovers.get(h);
			if (mover.pendingCombatStack != null) {
				var stack = mover.pendingCombatStack;
				mover.pendingCombatStack = null;
				launchCombat(h, stack);
				return; // battle takes over until resolved
			}
			if (mover.pendingTownVisit != null) {
				var town = mover.pendingTownVisit;
				mover.pendingTownVisit = null;
				if (h == hero) openTownScreen(town);
			}
		}

		// AI turn: end the turn once all AI heroes have stopped moving.
		switch (phase) {
			case PlayerTurn(id) if (id != humanId):
				var allDone = true;
				var aiPlayer = playerById(id);
				if (aiPlayer != null) {
					for (h in aiPlayer.heroes) {
						if (h.committedPath != null) { allDone = false; break; }
					}
					if (allDone && aiTurnPlanned) {
						gameState.turnController.endTurn();
						aiTurnPlanned = false;
					}
				}
			default:
		}
	}

	function playerById(id:Int):Player {
		for (p in gameState.players) if (p.id == id) return p;
		return null;
	}

	function openTownScreen(town:Town):Void {
		var current = gameState.players[0];
		setMenu(new TownScreen(town, current, hero));
	}

	function launchCombat(attackerHero:Hero, stack:WanderingStack):Void {
		var map = world.maps[attackerHero.mapIdx];
		var terrain = map.mapTile(stack.x, stack.y).terrain;
		var req = new CombatRequest(attackerHero.army, stack.army, terrain, attackerHero, null);
		battle = new BattleScene(req);
		var attackerOwner = playerById(attackerHero.owner);
		battle.isAttackerAI = attackerOwner != null && !attackerOwner.isHuman;
		activeCombatHero = attackerHero;
		activeCombatStack = stack;
		activeCombatMapIdx = attackerHero.mapIdx;
	}

	function checkLevelUp(h:Hero):Void {
		while (h.experience >= h.level * 1000) {
			h.experience -= h.level * 1000;
			h.level++;
			// Human heroes pick via dialog; AI auto-cycles to keep things moving.
			var owner = playerById(h.owner);
			if (owner != null && owner.isHuman) {
				pendingLevelUps.push(h);
			} else {
				switch (h.level % 4) {
					case 0: h.attack++;
					case 1: h.defense++;
					case 2: h.spellPower++;
					case 3: h.knowledge++;
				}
			}
		}
	}

	public function onLevelUpResolved():Void {
		showNextLevelUp();
	}

	function showNextLevelUp():Void {
		if (pendingLevelUps.length == 0) return;
		var h = pendingLevelUps.shift();
		setMenu(new LevelUpScreen(h));
	}

	function checkWinCondition():Void {
		if (gameWinner != null) return;
		var alive = [];
		for (p in gameState.players) {
			if (p.heroes.length > 0 || p.ownedTowns.length > 0) alive.push(p);
		}
		if (alive.length == 1) gameWinner = alive[0];
	}

	function applyCombatResult(result:CombatResult):Void {
		var map = world.maps[activeCombatMapIdx];
		// Always sync surviving armies back to their owners.
		activeCombatHero.army = result.attackerSurvivors;
		activeCombatStack.army = result.defenderSurvivors;

		if (result.winner == Attacker) {
			// Wandering stack is removed.
			for (i in 1...map.objects.length) {
				if (map.objects[i] == activeCombatStack) {
					map.objects[i] = null;
					map.mapTile(activeCombatStack.x, activeCombatStack.y).objectId = 0;
					break;
				}
			}
			lastCombatLog = '${activeCombatHero.name} wins! +${result.attackerXp} XP. Survivors: ${stackSummary(result.attackerSurvivors)}';
			activeCombatHero.experience += result.attackerXp;
			var preLevel = activeCombatHero.level;
			checkLevelUp(activeCombatHero);
			if (activeCombatHero.level > preLevel) lastCombatLog += '  LVL UP! lvl ${activeCombatHero.level}';
			// Hero with empty army is a corner case (Phase 13 sends them to tavern).
			if (result.attackerSurvivors.stacks.length == 0) {
				removeHeroFromMap(activeCombatHero, map);
				lastCombatLog += " (army empty - hero retreats)";
			}
		} else {
			// Hero defeated: remove from map.
			removeHeroFromMap(activeCombatHero, map);
			lastCombatLog = '${activeCombatHero.name} defeated by ${stackSummary(result.defenderSurvivors)}';
		}

		trace('[combat] ' + lastCombatLog);
		activeCombatHero = null;
		activeCombatStack = null;
		activeCombatMapIdx = -1;
	}

	function removeHeroFromMap(h:Hero, map:AdventureMap):Void {
		for (i in 1...map.objects.length) {
			if (map.objects[i] == h) {
				map.objects[i] = null;
				map.mapTile(h.x, h.y).objectId = 0;
				break;
			}
		}
		// Also remove from owning player's hero list so win condition fires.
		var owner = playerById(h.owner);
		if (owner != null) owner.heroes.remove(h);
		heroMovers.remove(h);
		checkWinCondition();
	}

	static function stackSummary(army:Army):String {
		if (army.stacks.length == 0) return "—";
		var parts = [];
		for (s in army.stacks) parts.push('${s.count} ${s.creature.name}');
		return parts.join(", ");
	}

	function tickBattle():Void {
		var c = battle.pixelToCell(input.mouseX, input.mouseY);
		battle.setHover(c.x, c.y);

		if (battle.isResolved()) {
			// Auto-dismiss when no human is in the loop, otherwise wait for Enter.
			var autoDismiss = battle.isAttackerAI;
			if (autoDismiss || input.endTurn.clicked) {
				// Sync mana spent during combat back to the heroes.
				if (battle.attackerHero != null) battle.attackerHero.mana = battle.attackerMana;
				if (battle.defenderHero != null) battle.defenderHero.mana = battle.defenderMana;
				var result = battle.buildResult();
				battle = null;
				if (BOOT_INTO_COMBAT_TEST) {
					setMenu(new TitleMenu());
				} else {
					applyCombatResult(result);
					showNextLevelUp();
				}
			}
			return;
		}

		if (input.rightClick.clicked) {
			battle.cancelPreview();
		}

		if (input.leftClick.clicked) {
			var menuIdx = game.render.BattleRenderer.hitTestActionMenu(battle, input.mouseX, input.mouseY);
			if (menuIdx >= 0) {
				battle.pickActionMenu(menuIdx);
			} else {
				var cc = battle.pixelToCell(input.mouseX, input.mouseY);
				battle.commitClick(cc.x, cc.y);
			}
		}
		if (input.combatSpell.clicked)   battle.toggleSpellMode();
		if (input.combatEndTurn.clicked) battle.endSideTurn();

		battle.tick();
	}

	override public function renderFrame() {
		gpuRenderer.beginFrame();

		if (battle != null) {
			screen.clear(0xFF101418);
			BattleRenderer.render(battle, screen, input.mouseX, input.mouseY);
		} else if (menu != null) {
			menu.render(screen);
		} else if (gameWinner != null) {
			screen.clear(0xFF101418);
			renderEndScreen();
		} else {
			updateCamera();
			world.maps[activeMapIndex].renderBackground(screen, camX, camY, TerrainSprites.tileW, TerrainSprites.tileH);
			screen.setOffset(0, 0);
			renderPathPreview();
			renderMapObjects();
			renderFog();
			if (hero != null && activeMapIndex == hero.mapIdx) MapObjectRenderer.render(hero, screen, camX, camY);
			renderDebugBanner();
			renderHeroHud();
			renderHoverTooltip();
			renderMinimap();
			if (debugOverlay) renderDebugOverlay();
		}

		if (!hxd.Window.getInstance().isFocused) renderFocusNagger();

		renderCursor();

		gpuRenderer.endFrame();
	}

	function renderCursor():Void {
		// Software cursor overlay so menus and adventure share one mouse
		// affordance (debug ui).
		var col    = Color.get(-1, 555, 555, 555);
		var shadow = Color.get(-1, 100, 100, 100);
		Font.draw("+", screen, input.mouseX - 2, input.mouseY - 2, shadow);
		Font.draw("+", screen, input.mouseX - 3, input.mouseY - 3, col);
	}

	function handleClick():Void {
		var t = input.screenToTile(camX, camY, TerrainSprites.tileW);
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
		var targetX:Int;
		var targetY:Int;
		if (hero != null && activeMapIndex == hero.mapIdx) {
			targetX = Std.int(hero.pixelX()) - Std.int(screen.w / 2);
			targetY = Std.int(hero.pixelY()) - Std.int(screen.h / 2);
			var maxX = m.w * TerrainSprites.tileW - screen.w;
			var maxY = m.h * TerrainSprites.tileH - screen.h;
			if (maxX < 0) maxX = 0;
			if (maxY < 0) maxY = 0;
			if (targetX < 0) targetX = 0; else if (targetX > maxX) targetX = maxX;
			if (targetY < 0) targetY = 0; else if (targetY > maxY) targetY = maxY;
		} else {
			targetX = 0;
			targetY = 0;
		}
		// Lerp toward the target so map switches glide; snap when close.
		var dx = targetX - camX;
		var dy = targetY - camY;
		if (dx * dx + dy * dy < 4) { camX = targetX; camY = targetY; return; }
		camX += Std.int(dx * 0.25);
		camY += Std.int(dy * 0.25);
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
			screen, 0, screen.h - 24, col);
		Font.draw(resourceBar(current.resources), screen, 0, screen.h - 16, col);
		Font.draw('${hero.name}   MP ${hero.movementRemaining} / ${hero.maxMovement}',
			screen, 0, screen.h - 8, dim);

		// Last combat or pickup log on the second HUD row.
		var msg = heroMover.lastInteractionLog.length > 0
			? heroMover.lastInteractionLog
			: lastCombatLog;
		if (msg.length > 0) Font.draw(msg, screen, 0, 8, dim);
	}

	static function resourceBar(r:Resources):String {
		return 'Au:${r.gold}  Wd:${r.wood}  Or:${r.ore}  Cr:${r.crystal}  Gm:${r.gems}  Sl:${r.sulfur}  Hg:${r.mercury}';
	}

	function renderMapObjects():Void {
		var m = world.maps[activeMapIndex];
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		for (i in 1...m.objects.length) {
			var o = m.objects[i];
			if (o == null) continue;
			if (o == hero) continue;
			if (fogEnabled && fog != null && fog.get(o.x, o.y) == Fog.UNSEEN) continue;
			MapObjectRenderer.render(o, screen, camX, camY);
		}
	}

	function renderFog():Void {
		if (!fogEnabled) return;
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		if (fog == null) return;
		var m = world.maps[activeMapIndex];
		var fogPalette = new TerrainPalette(Color.get(0, 0, 0, 0));
		var x0 = Std.int(camX / TerrainSprites.tileW);
		var y0 = Std.int(camY / TerrainSprites.tileH);
		var x1 = Std.int((camX + screen.w) / TerrainSprites.tileW) + 1;
		var y1 = Std.int((camY + screen.h) / TerrainSprites.tileH) + 1;
		screen.setOffset(camX, camY);
		for (ty in y0...y1) {
			if (ty < 0 || ty >= m.h) continue;
			for (tx in x0...x1) {
				if (tx < 0 || tx >= m.w) continue;
				if (fog.get(tx, ty) != Fog.UNSEEN) continue;
				TerrainSprites.renderMeta(screen, tx, ty, "BASE_FULL", fogPalette);
			}
		}
		screen.setOffset(0, 0);
	}

	function renderPathPreview():Void {
		if (hero.pendingPath == null) return;
		var reachableCol = Color.get(-1, 252, 252, 252); // bright green
		var blockedCol   = Color.get(-1, 511, 511, 511); // red-orange
		var prevMap = hero.mapIdx;
		var prevX = hero.x;
		var prevY = hero.y;
		for (i in 0...hero.pendingPath.length) {
			var step = hero.pendingPath[i];
			var col = step.cumulativeCost <= hero.movementRemaining ? reachableCol : blockedCol;
			if (step.map == activeMapIndex && prevMap == activeMapIndex) {
					MovementArrowRenderer.renderInCell(screen,
						step.x * TerrainSprites.tileW - camX,
						step.y * TerrainSprites.tileH - camY,
						TerrainSprites.tileW, TerrainSprites.tileH,
						step.x - prevX, step.y - prevY,
						col, i < hero.pendingPath.length - 1);
			}
			prevMap = step.map;
			prevX = step.x;
			prevY = step.y;
		}
	}

	static inline var MM_PIXEL = 1;
	static inline var MM_PAD = 3;

	function renderMinimap():Void {
		var m = world.maps[activeMapIndex];
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		var mw = m.w * MM_PIXEL;
		var mh = m.h * MM_PIXEL;
		var ox = screen.w - mw - MM_PAD;
		var oy = MM_PAD;

		// Frame.
		gpuRenderer.fillRect(ox - 1, oy - 1, mw + 2, mh + 2, 0xFFCCCCCC);
		gpuRenderer.fillRect(ox,     oy,     mw,     mh,     0xFF000000);

		for (y in 0...m.h) {
			for (x in 0...m.w) {
				if (fogEnabled && fog != null && fog.get(x, y) == Fog.UNSEEN) continue;
				var t = m.mapTile(x, y);
				gpuRenderer.fillRect(ox + x * MM_PIXEL, oy + y * MM_PIXEL, MM_PIXEL, MM_PIXEL,
					terrainColor(t.terrain, t.passable));
			}
		}

		// Static map objects (mines, towns, piles, wandering stacks, AI heroes).
		for (i in 1...m.objects.length) {
			var o = m.objects[i];
			if (o == null) continue;
			if (o == hero) continue;
			if (fogEnabled && fog != null && fog.get(o.x, o.y) == Fog.UNSEEN) continue;
			gpuRenderer.fillRect(ox + o.x * MM_PIXEL, oy + o.y * MM_PIXEL, MM_PIXEL, MM_PIXEL, objectColor(o));
		}

		// Player hero (always bright).
		if (hero != null && hero.mapIdx == activeMapIndex) {
			gpuRenderer.fillRect(ox + hero.x * MM_PIXEL, oy + hero.y * MM_PIXEL, MM_PIXEL, MM_PIXEL, 0xFFFFFFFF);
		}

		// Camera viewport rectangle.
		var vx0 = Std.int(camX / TerrainSprites.tileW);
		var vy0 = Std.int(camY / TerrainSprites.tileH);
		var vx1 = Std.int((camX + screen.w - 1) / TerrainSprites.tileW);
		var vy1 = Std.int((camY + screen.h - 1) / TerrainSprites.tileH);
		if (vx0 < 0) vx0 = 0;
		if (vy0 < 0) vy0 = 0;
		if (vx1 >= m.w) vx1 = m.w - 1;
		if (vy1 >= m.h) vy1 = m.h - 1;
		var rectCol = 0xFFFFB000;
		var rx = ox + vx0 * MM_PIXEL;
		var ry = oy + vy0 * MM_PIXEL;
		var rw = (vx1 - vx0 + 1) * MM_PIXEL;
		var rh = (vy1 - vy0 + 1) * MM_PIXEL;
		gpuRenderer.fillRect(rx,          ry,          rw, 1, rectCol);
		gpuRenderer.fillRect(rx,          ry + rh - 1, rw, 1, rectCol);
		gpuRenderer.fillRect(rx,          ry,          1,  rh, rectCol);
		gpuRenderer.fillRect(rx + rw - 1, ry,          1,  rh, rectCol);
	}

	static function terrainColor(t:game.exploration.MapTile.TerrainType, passable:Bool):Int {
		return switch (t) {
			case Grass: 0xFF345834;
			case Dirt:  0xFF6b4a2e;
			case Sand:  0xFFcab885;
			case Snow:  0xFFdce4ec;
			case Swamp: 0xFF3a4628;
			case Rough: 0xFF7c6852;
			case Lava:  0xFFc04020;
			case Water: 0xFF2c4880;
			case Road:  0xFF8a734a;
			case Rock:  0xFF202020;
			case Wall:  0xFF181818;
			default:    0xFF444444;
		}
	}

	static function objectColor(o:game.exploration.MapObject):Int {
		if (Std.isOfType(o, Town))           return 0xFFFFFFFF;
		if (Std.isOfType(o, Mine))           return 0xFFFFD700;
		if (Std.isOfType(o, ResourcePile))   return 0xFFFFFF80;
		if (Std.isOfType(o, WanderingStack)) return 0xFFFF4040;
		if (Std.isOfType(o, Hero))           return 0xFF40C0FF; // enemy hero
		return 0xFFCCCCCC;
	}

	function renderHoverTooltip():Void {
		var t = input.screenToTile(camX, camY, TerrainSprites.tileW);
		var m = world.maps[activeMapIndex];
		if (!m.inBounds(t.tx, t.ty)) return;
		var fog = gameState.players[0].fogByMap[activeMapIndex];
		if (fogEnabled && fog != null && fog.get(t.tx, t.ty) == Fog.UNSEEN) return;
		var tile = m.mapTile(t.tx, t.ty);
		if (tile.objectId <= 0) return;
		var o = m.objects[tile.objectId];
		if (o == null) return;
		var label = describeObject(o);
		if (label == null) return;
		var col = Color.get(0, 555, 555, 555);
		var x = input.mouseX + 6;
		var y = input.mouseY - 8;
		if (y < 0) y = input.mouseY + 8;
		if (x + label.length * 8 > screen.w) x = screen.w - label.length * 8;
		Font.draw(label, screen, x, y, col);
	}

	static function describeObject(o:game.exploration.MapObject):String {
		if (Std.isOfType(o, ResourcePile)) {
			var p:ResourcePile = cast o;
			return '${p.amount} ${p.kind.shortName()}';
		}
		if (Std.isOfType(o, Mine)) {
			var m:Mine = cast o;
			var ownerStr = m.owner < 0 ? "neutral" : (m.owner == 0 ? "yours" : "rival");
			return '${m.kind.shortName()} mine (+${m.dailyYield}/day, $ownerStr)';
		}
		if (Std.isOfType(o, Town)) {
			var t:Town = cast o;
			var ownerStr = t.owner < 0 ? "neutral" : (t.owner == 0 ? "yours" : "rival");
			return '${t.name} ($ownerStr)';
		}
		if (Std.isOfType(o, WanderingStack)) {
			var s:WanderingStack = cast o;
			if (s.army.stacks.length == 0) return "empty stack";
			var first = s.army.stacks[0];
			return '${first.count} ${first.creature.name}';
		}
		if (Std.isOfType(o, Hero)) {
			var h:Hero = cast o;
			return '${h.name} lvl ${h.level}';
		}
		return null;
	}

	function renderEndScreen():Void {
		var col = Color.get(0, 552, 552, 552);
		var msg = (gameWinner.id == 0) ? "VICTORY!" : "DEFEAT...";
		var x = Std.int((screen.w - msg.length * 8) / 2);
		var y = Std.int(screen.h / 2 - 4);
		Font.draw(msg, screen, x, y, col);
		Font.draw('${gameWinner.name} controls the realm', screen, Std.int((screen.w - 31 * 8) / 2), y + 12, col);
	}

	function renderDebugOverlay():Void {
		var m = world.maps[activeMapIndex];
		var t = input.screenToTile(camX, camY, TerrainSprites.tileW);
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

	static function terrainName(t:game.exploration.MapTile.TerrainType):String {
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
