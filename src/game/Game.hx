package game;

import engine.Engine;
import engine.gfx.AtlasLoader;
import engine.gfx.ChromeText;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.SpriteRegistry;
import engine.gfx.ttf.RuntimeFont;
import engine.level.tile.Tile;
import hxd.Window;
import game.Scene;
import game.SceneTransition;
import game.combat.Creatures;
import game.level.tile.TerrainSprites;
import game.scenes.BootScene;
import game.scenes.ResultScreen;

class Game extends Engine {
	public static inline var NAME = "Haxecraft";

	var input = new InputHandler();
	var scene:Scene;

	public var spriteRegistry:SpriteRegistry;

	public static function main() {
		hxd.Res.initLocal();
		new Game();
	}

	override function init() {
		super.init();
		var window = Window.getInstance();
		window.title = NAME;

		initScreen(Layout.SCREEN_W, Layout.SCREEN_H);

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

		try {
			var ttf = hxd.Res.load("assets/font/mago2.ttf").entry.getBytes();
			var font = RuntimeFont.build(ttf, 12);
			ChromeText.setFont(font);
		} catch (e:Dynamic) {
			trace('[chrome-text] runtime TTF load failed ($e); using DefaultFont');
		}

		try {
			var ttf3 = hxd.Res.load("assets/font/mago3.ttf").entry.getBytes();
			var largeFont = RuntimeFont.build(ttf3, 16);
			ChromeText.setLargeFont(largeFont);
		} catch (e:Dynamic) {
			trace('[chrome-text] mago3 load failed ($e); large text falls back to body font');
		}

		TerrainSprites.init(spriteRegistry);
		Tile.grass.spriteId = TerrainSprites.TILE_GRASS;
		Creatures.init();

		scene = new BootScene();
	}

	override public function tick() {
		super.tick();
		if (!Window.getInstance().isFocused) {
			input.releaseAll();
			return;
		}

		input.updateKeys();
		input.tick();

		if (scene == null) return;
		scene.tick(input);
		applyTransition(scene.getTransition());
	}

	override public function renderFrame() {
		gpuRenderer.beginFrame();
		ChromeText.beginFrame();

		screen.clear(0xFF000000);
		if (scene != null) scene.render(screen, input);

		ChromeText.endFrame();
		gpuRenderer.endFrame();
	}

	function applyTransition(t:SceneTransition):Void {
		switch t {
			case None:
				// keep current scene
			case ToResult(result):
				scene.dispose();
				scene = new ResultScreen(result);
			case Quit:
				scene.dispose();
				scene = null;
				hxd.System.exit();
		}
	}
}
