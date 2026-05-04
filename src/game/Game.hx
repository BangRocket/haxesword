package game;

import engine.Engine;
import engine.gfx.AtlasLoader;
import engine.gfx.Font;
import engine.gfx.SpriteRegistry;
import engine.level.Level;
import engine.level.tile.Tile;
import engine.screen.Menu;
import game.screen.TitleMenu;
import hxd.Window;

class Game extends Engine {
	public static inline var NAME = "Haxecraft";

	var input = new InputHandler();
	var level:Level;

	public var menu:Menu;
	public var spriteRegistry:SpriteRegistry;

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

		level = new Level(64, 64);

		setMenu(new TitleMenu());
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
		} else {
			level.tick();
		}
	}

	override public function renderFrame() {
		gpuRenderer.beginFrame();

		if (menu != null) {
			menu.render(screen);
		} else {
			level.renderBackground(screen, 0, 0);
		}

		if (!hxd.Window.getInstance().isFocused) renderFocusNagger();

		gpuRenderer.endFrame();
	}
}
