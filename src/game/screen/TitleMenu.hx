package game.screen;

import engine.gfx.SpriteId;

/**
 * Mouse-driven debug title menu. Replaces the keyboard-arrow menu
 * until proper UI chrome lands.
 */
class TitleMenu extends DebugMenu {
	public static var titleLogoBaseId:SpriteId = SpriteId.NONE;

	public function new() {
		super("HAXECRAFT");
		subtitle = "(debug ui — click a row)";
		canEscape = false;
		add(new DebugMenuItem("Start game", function() {
			closeMenu();
		}));
		add(new DebugMenuItem("Quit", function() {
			hxd.System.exit();
		}));
	}
}
