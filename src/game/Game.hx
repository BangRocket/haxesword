package game;

import engine.Engine;
import engine.gfx.AtlasLoader;
import engine.gfx.ChromeText;
import engine.gfx.ttf.RuntimeFont;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.SpriteRegistry;
import engine.level.tile.Tile;
import engine.screen.Menu;
import game.render.AdventureRenderer;
import game.render.BattleRenderer;
import game.render.MapObjectRenderer;
import game.screen.HaxeUiDebugMenu;
import game.screen.LevelUpScreen;
import game.screen.TitleMenu;
import game.screen.TownScreen;
import hxd.Window;
import game.combat.Army;
import game.combat.CombatDirector;
import game.combat.CreatureStack;
import game.combat.Creatures;
import game.combat.BattleScene;
import game.combat.CombatRequest;
import game.combat.CombatResult;
import game.core.GameState;
import game.core.Player;
import game.core.Resources;
import game.core.TurnManager;
import game.exploration.AdventureMap;
import game.exploration.AdventureInputController;
import game.exploration.DemoWorldBuilder;
import game.exploration.Hero;
import game.exploration.HeroMovementController;
import game.exploration.Town;
import game.exploration.WanderingStack;
import game.exploration.World;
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

	public var combatDirector:CombatDirector;
	public var turnManager:TurnManager;
	var lastCombatLog:String = "";

	public var debugOverlay:Bool = false;
	public var fogEnabled:Bool = true;
	var debugMenu:HaxeUiDebugMenu;
	var camX:Int = 0;
	var camY:Int = 0;

	var adventureRenderer:AdventureRenderer;
	var adventureInput:AdventureInputController;

	public static function main() {
		hxd.Res.initLocal();
		new Game();
	}

	override function init() {
		super.init();
		var window = Window.getInstance();
		window.title = NAME;

		initScreen(Layout.SCREEN_W, Layout.SCREEN_H);

		// Window is created at compile-time-configured 1440x864 (build.hxml
		// -D windowSize). Just center it on the active monitor here, no
		// post-creation resize.
		#if hlsdl
		@:privateAccess window.window.center();
		#end

		updateDisplayScale();

		Tile.init();

		spriteRegistry = new SpriteRegistry();
		AtlasLoader.loadManifest("atlases/ui.json",       spriteRegistry);
		AtlasLoader.loadManifest("atlases/font.json",     spriteRegistry);
		AtlasLoader.loadManifest("atlases/terrain.json",  spriteRegistry);
		AtlasLoader.loadManifest("atlases/heroes.json",   spriteRegistry);
		AtlasLoader.loadManifest("atlases/items.json",    spriteRegistry);
		AtlasLoader.loadManifest("atlases/monsters.json", spriteRegistry);
		Font.init(spriteRegistry);
		screen.spriteRegistry = spriteRegistry;

		// Mago is a pixel-art TTF family designed at native sizes:
		//   mago1=8px, mago2=12px, mago3=16px.
		// fontbm bakes each at its design size to keep glyphs pixel-perfect.
		// Pick the one that matches the chrome's text band height; the others
		// stay on disk as alternates.
		try {
			var ttf = hxd.Res.load("assets/font/mago2.ttf").entry.getBytes();
			var font = RuntimeFont.build(ttf, 12);
			ChromeText.setFont(font);
		} catch (e:Dynamic) {
			trace('[chrome-text] runtime TTF load failed ($e); using DefaultFont');
		}
		// mago3 at 16px serves the action-menu / dropdown rows that need a
		// taller line height to align with the FRAME_MENU_SELECTOR sprites.
		try {
			var ttf3 = hxd.Res.load("assets/font/mago3.ttf").entry.getBytes();
			var largeFont = RuntimeFont.build(ttf3, 16);
			ChromeText.setLargeFont(largeFont);
		} catch (e:Dynamic) {
			trace('[chrome-text] mago3 load failed ($e); large text falls back to body font');
		}

		TerrainSprites.init(spriteRegistry);
		Tile.grass.spriteId       = TerrainSprites.TILE_GRASS;
		TitleMenu.titleLogoBaseId = spriteRegistry.get("TITLE_LOGO_BASE");
		MapObjectRenderer.heroBodyTL = spriteRegistry.get("HERO_BODY_TL");
		MapObjectRenderer.heroBodyTR = spriteRegistry.get("HERO_BODY_TR");
		MapObjectRenderer.heroBodyBL = spriteRegistry.get("HERO_BODY_BL");
		MapObjectRenderer.heroBodyBR = spriteRegistry.get("HERO_BODY_BR");

		Creatures.init();

		var demo = DemoWorldBuilder.build();
		gameState = demo.gameState;
		hero = demo.hero;
		heroMover = demo.heroMover;
		heroMovers = demo.heroMovers;
		activeMapIndex = demo.activeMapIndex;

		combatDirector = new CombatDirector();
		turnManager = new TurnManager(gameState.turnController);
		adventureRenderer = new AdventureRenderer(gameState, hero, heroMover, spriteRegistry, gpuRenderer);
		adventureInput = new AdventureInputController();

		// HaxeUI debug panel — toggled with F10. Pass our 2d scene as the
		// root so the Heaps backend can resolve scene/camera lookups.
		haxe.ui.Toolkit.theme = "dark";
		haxe.ui.Toolkit.init({ root: s2d });
		debugMenu = new HaxeUiDebugMenu(this);

		if (BOOT_INTO_COMBAT_TEST) {
			combatDirector.battle = new BattleScene(CombatDirector.buildTestRequest());
		} else {
			setMenu(new TitleMenu());
		}
	}

	public function setMenu(menu:Menu) {
		this.menu = menu;
		if (menu != null) {
			menu.init(cast this, input);
			menu.closeCallback = function() setMenu(null);
		}
	}

	override public function tick() {
		super.tick();
		if (!hxd.Window.getInstance().isFocused) {
			input.releaseAll();
			return;
		}

		input.updateKeys();
		input.tick();

		if (combatDirector.gameWinner != null) {
			return;
		}

		if (combatDirector.battle != null) {
			var result = combatDirector.tick(input);
			if (result != null) {
				if (BOOT_INTO_COMBAT_TEST) {
					setMenu(new TitleMenu());
				} else {
					lastCombatLog = combatDirector.applyResult(result, world, gameState.players, heroMovers);
					var h = combatDirector.dequeueLevelUp();
					if (h != null) {
						var screen = new LevelUpScreen(h);
						screen.onResolved = function() {
							var next = combatDirector.dequeueLevelUp();
							if (next != null) {
								var s = new LevelUpScreen(next);
								s.onResolved = screen.onResolved;
								setMenu(s);
							}
						};
						setMenu(screen);
					}
				}
			}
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
		if (input.load.clicked) {
			SaveLoad.load(this);
			turnManager.turnController = gameState.turnController;
		}

		// Human input during human turn.
		if (turnManager.isHumanTurn()) {
			// Suppress world clicks while the debug panel is visible so
			// button clicks don't pierce through to the map.
			if (debugMenu == null || !debugMenu.visible) {
				adventureInput.tick(input, hero, world, activeMapIndex, camX, camY);
			}
			if (input.endTurn.clicked) {
				turnManager.endTurn();
			}
		}

		turnManager.tick(world, gameState.players);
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
		if (turnManager.checkAIAutoEnd(gameState.players)) {
			turnManager.endTurn();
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
		var attackerOwner = playerById(attackerHero.owner);
		var isAI = attackerOwner != null && !attackerOwner.isHuman;
		// Battle FoW is a cosmetic gray-out; default it off and let players
		// turn it on per-battle if/when we add a UI toggle. The world-map
		// `fogEnabled` flag still gates strategic-layer fog independently.
		combatDirector.launch(attackerHero, stack, terrain, isAI, false);
	}

	override public function renderFrame() {
		gpuRenderer.beginFrame();
		ChromeText.beginFrame();

		if (combatDirector.battle != null) {
			screen.clear(Chrome.BG_DARK);
			BattleRenderer.render(combatDirector.battle, screen, input.mouseX, input.mouseY);
		} else if (menu != null) {
			menu.render(screen);
		} else {
			var cam = AdventureRenderer.updateCamera(world, hero, activeMapIndex, camX, camY);
			camX = cam.x;
			camY = cam.y;
			adventureRenderer.render(screen, input, camX, camY, activeMapIndex, fogEnabled, debugOverlay, lastCombatLog, adventureInput.lastClickedTile, combatDirector.gameWinner);
		}

		if (!hxd.Window.getInstance().isFocused) renderFocusNagger();

		renderCursor();

		ChromeText.endFrame();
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

	}
