package game.screen;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import engine.screen.Menu;

/**
 * Mouse-driven debug menu. Renders a title plus a vertical list of
 * clickable rows; hovered row highlights, click triggers its action.
 * Subclasses can override renderHeader / renderFooter to add custom
 * chrome around the list (see TownScreen).
 *
 * This is a temporary debug UI until proper menu chrome lands.
 */
class DebugMenu extends Menu {
	public static inline var ROW_X = 8;
	public static inline var ROW_H = 12;

	public var title:String;
	public var subtitle:String = "";
	public var statusLine:String = "";
	public var items:Array<DebugMenuItem> = [];
	public var hoverIndex:Int = -1;
	public var canEscape:Bool = true;

	public function new(title:String) {
		super();
		this.title = title;
	}

	public function add(item:DebugMenuItem):DebugMenu {
		items.push(item);
		return this;
	}

	override public function tick():Void {
		if (canEscape && input.menu.clicked) { closeMenu(); return; }

		var rowY0 = listRowY0();
		hoverIndex = -1;
		for (i in 0...items.length) {
			var y = rowY0 + i * ROW_H;
			if (input.mouseY >= y && input.mouseY < y + ROW_H) { hoverIndex = i; break; }
		}
		if (input.leftClick.clicked && hoverIndex >= 0 && items[hoverIndex].enabled) {
			items[hoverIndex].action();
		}
	}

	public function closeMenu():Void {
		var g:game.Game = cast engine;
		g.setMenu(null);
	}

	public function listRowY0():Int return 32;

	override public function render(screen:Screen):Void {
		screen.clear(0xFF0c1014);
		renderHeader(screen);
		renderItems(screen);
		renderFooter(screen);
	}

	function renderHeader(screen:Screen):Void {
		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);
		Font.draw(title, screen, ROW_X, 8, col);
		if (subtitle.length > 0) Font.draw(subtitle, screen, ROW_X, 18, dim);
	}

	function renderItems(screen:Screen):Void {
		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);
		var hi  = Color.get(0, 252, 252, 252);
		var bad = Color.get(0, 411, 411, 411);
		var rowY0 = listRowY0();
		for (i in 0...items.length) {
			var item = items[i];
			var y = rowY0 + i * ROW_H;
			var hovered = i == hoverIndex && item.enabled;
			var rowCol = !item.enabled ? bad : (hovered ? hi : col);
			Font.draw((hovered ? "> " : "  ") + item.label, screen, ROW_X, y, rowCol);
			if (item.subtitle.length > 0) Font.draw("    " + item.subtitle, screen, ROW_X, y + 4, dim);
		}
	}

	function renderFooter(screen:Screen):Void {
		var col = Color.get(0, 555, 555, 555);
		var dim = Color.get(0, 333, 333, 333);
		if (statusLine.length > 0) Font.draw(statusLine, screen, ROW_X, screen.h - 16, dim);
		if (canEscape) Font.draw("[Esc] close", screen, ROW_X, screen.h - 8, col);
	}
}
