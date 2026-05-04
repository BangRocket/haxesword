package game;

import engine.Engine;
import engine.gfx.AtlasLoader;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.SpriteRegistry;
import engine.level.tile.Tile;
import engine.screen.Menu;
import game.screen.TitleMenu;
import hxd.Window;
import strategy.world.AdventureMap;
import strategy.world.StairLink;
import strategy.world.World;

class Game extends Engine {
	public static inline var NAME = "Haxecraft";

	var input = new InputHandler();

	public var menu:Menu;
	public var spriteRegistry:SpriteRegistry;

	public var world:World;
	public var activeMapIndex:Int = 0;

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
		Font.init(spriteRegistry);
		screen.spriteRegistry = spriteRegistry;

		Tile.grass.spriteId       = spriteRegistry.get("TILE_GRASS");
		Tile.terrainSheetIdx      = Tile.grass.spriteId.getSheetIndex();
		TitleMenu.titleLogoBaseId = spriteRegistry.get("TITLE_LOGO_BASE");

		buildDemoWorld();

		setMenu(new TitleMenu());
	}

	function buildDemoWorld() {
		var sky      = new AdventureMap(40, 40, 0);
		var surface  = new AdventureMap(40, 40, 1);
		var deep     = new AdventureMap(40, 40, 2);

		// Visual variety: stamp a few non-grass tiles on each so the maps look distinct.
		stampPond(surface, 8, 8, 4);
		stampStripeOf(surface, Tile.sand, 0, 30, 40, 1);
		stampPatch(surface, Tile.dirt, 25, 18, 5, 4);

		stampStripeOf(deep, Tile.rock, 0, 0, 40, 4);
		stampStripeOf(deep, Tile.rock, 0, 36, 40, 4);
		stampPatch(deep, Tile.dirt, 18, 18, 6, 6);

		stampPatch(sky, Tile.sand, 4, 4, 6, 6);
		stampPatch(sky, Tile.sand, 28, 28, 6, 6);

		// Coloring per map (uses the existing tile-render palette knobs).
		sky.grassColor = 444;
		sky.dirtColor = 333;
		sky.sandColor = 555;
		deep.grassColor = 211;
		deep.dirtColor = 222;
		deep.sandColor = 332;

		world = new World([sky, surface, deep]);
		world.addStair(new StairLink({map: 1, x: 20, y: 20}, {map: 2, x: 20, y: 20}));
		world.addStair(new StairLink({map: 1, x: 5,  y: 5 }, {map: 0, x: 35, y: 35}));

		activeMapIndex = 1; // start on surface
	}

	static function stampPatch(map:AdventureMap, tile:Tile, x:Int, y:Int, w:Int, h:Int):Void {
		for (yy in y...(y + h)) for (xx in x...(x + w)) {
			if (map.inBounds(xx, yy)) map.setTile(xx, yy, tile, 0);
		}
	}

	static function stampStripeOf(map:AdventureMap, tile:Tile, x:Int, y:Int, w:Int, h:Int):Void {
		stampPatch(map, tile, x, y, w, h);
	}

	static function stampPond(map:AdventureMap, cx:Int, cy:Int, r:Int):Void {
		for (yy in (cy - r)...(cy + r + 1)) for (xx in (cx - r)...(cx + r + 1)) {
			var dx = xx - cx, dy = yy - cy;
			if (dx * dx + dy * dy <= r * r && map.inBounds(xx, yy)) {
				map.setTile(xx, yy, Tile.water, 0);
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

		if (menu != null) {
			menu.tick();
			return;
		}

		if (input.debugMap.clicked) {
			activeMapIndex = (activeMapIndex + 1) % world.maps.length;
		}

		if (input.debugInfo.clicked) {
			var m = world.maps[activeMapIndex];
			trace('[debug] activeMap=$activeMapIndex w=${m.w} h=${m.h} stairCount=${world.stairsByMap[activeMapIndex].length} totalStairs=${world.stairs.length}');
		}

		world.maps[activeMapIndex].tick();
	}

	override public function renderFrame() {
		gpuRenderer.beginFrame();

		if (menu != null) {
			menu.render(screen);
		} else {
			world.maps[activeMapIndex].renderBackground(screen, 0, 0);
			renderDebugBanner();
		}

		if (!hxd.Window.getInstance().isFocused) renderFocusNagger();

		gpuRenderer.endFrame();
	}

	function renderDebugBanner():Void {
		Font.draw('Map ${activeMapIndex + 1} / ${world.maps.length}   [Tab] cycle   [F1] debug', screen, 0, 0, Color.get(0, 555, 555, 555));
	}
}
