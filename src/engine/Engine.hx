package engine;

import engine.gfx.ChromeText;
import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.GpuRenderer;
import engine.gfx.Screen;
import engine.gfx.SpriteSheet;
import engine.screen.Menu;
import hxd.Window;

class Engine extends hxd.App {
	public static var WIDTH:Int = 320;
	public static var HEIGHT:Int = 240;
	public static var SCALE:Float = 4;
	public static var displayOffsetX = 0;
	public static var displayOffsetY = 0;

	public var screen:Screen;
	public var lightScreen:Screen;
	public var gpuRenderer:GpuRenderer;
	public var tickCount = 0;

	var accumulator = 0.0;

	override function init() {
		Screen.initPalette();
	}

	function initScreen(w:Int, h:Int) {
		WIDTH = w;
		HEIGHT = h;
		screen = new Screen(w, h);
		lightScreen = new Screen(w, h);
		gpuRenderer = new GpuRenderer(w, h, s2d);
		screen.gpu = gpuRenderer;
		// HUD chrome text layer (TTF). Sits on top of the sprite layers.
		ChromeText.init(s2d);
	}

	override function update(dt:Float) {
		accumulator += dt * 60;
		while (accumulator >= 1) {
			tick();
			accumulator--;
		}
		renderFrame();
	}

	public function tick() {
		tickCount++;
	}

	public function renderFrame() {
		gpuRenderer.beginFrame();
		gpuRenderer.endFrame();
	}

	function updateDisplayScale() {
		var window = Window.getInstance();
		var w = window.width;
		var h = window.height;
		var sx = w / WIDTH;
		var sy = h / HEIGHT;
		gpuRenderer.setScale(sx, sy);
		ChromeText.setScale(sx, sy);
		displayOffsetX = 0;
		displayOffsetY = 0;
		SCALE = sx < sy ? sx : sy;
	}

	override function onResize() {
		updateDisplayScale();
	}

	public function renderFocusNagger() {
		var msg = "Click to focus!";
		var xx = Std.int((WIDTH - msg.length * 8) / 2);
		var yy = Std.int((HEIGHT - 8) / 2);
		var w = msg.length;
		var h = 1;
		var frameCol = Color.get(-1, 1, 5, 445);

		screen.renderSpriteColored(xx - 8, yy - 8, Font.frameCornerId, frameCol, 0);
		screen.renderSpriteColored(xx + w * 8, yy - 8, Font.frameCornerId, frameCol, 1);
		screen.renderSpriteColored(xx - 8, yy + 8, Font.frameCornerId, frameCol, 2);
		screen.renderSpriteColored(xx + w * 8, yy + 8, Font.frameCornerId, frameCol, 3);
		for (x in 0...w) {
			screen.renderSpriteColored(xx + x * 8, yy - 8, Font.frameEdgeHId, frameCol, 0);
			screen.renderSpriteColored(xx + x * 8, yy + 8, Font.frameEdgeHId, frameCol, 2);
		}
		for (y in 0...h) {
			screen.renderSpriteColored(xx - 8, yy + y * 8, Font.frameEdgeVId, frameCol, 0);
			screen.renderSpriteColored(xx + w * 8, yy + y * 8, Font.frameEdgeVId, frameCol, 1);
		}

		if (Std.int(tickCount / 20) % 2 == 0)
			Font.draw(msg, screen, xx, yy, Color.get(5, 333, 333, 333));
		else
			Font.draw(msg, screen, xx, yy, Color.get(5, 555, 555, 555));
	}
}
