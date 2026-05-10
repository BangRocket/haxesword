package engine.gfx;

class Font {
	static var chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ      0123456789.,!?'\"-+=/\\%()<>:;     ";

	static var charMap:haxe.ds.IntMap<Int> = {
		var m = new haxe.ds.IntMap<Int>();
		for (i in 0...chars.length) {
			var code = chars.charCodeAt(i);
			if (code != null && code != " ".code && !m.exists(code)) m.set(code, i);
		}
		m;
	};

	static inline var UPPER_DELTA = "a".code - "A".code;

	public static var glyphIds:Array<SpriteId>;
	public static var frameCornerId:SpriteId = SpriteId.NONE;
	public static var frameEdgeHId:SpriteId = SpriteId.NONE;
	public static var frameEdgeVId:SpriteId = SpriteId.NONE;

	// 16x16 menu-frame 9-slice + center fill, used by both the in-battle
	// dropdown menu and the chrome panels (top bar, side panels, bottom strip).
	public static var menuTL:SpriteId = SpriteId.NONE;
	public static var menuTR:SpriteId = SpriteId.NONE;
	public static var menuBL:SpriteId = SpriteId.NONE;
	public static var menuBR:SpriteId = SpriteId.NONE;
	public static var menuET:SpriteId = SpriteId.NONE;
	public static var menuEB:SpriteId = SpriteId.NONE;
	public static var menuEL:SpriteId = SpriteId.NONE;
	public static var menuER:SpriteId = SpriteId.NONE;
	public static var menuFill:SpriteId = SpriteId.NONE;

	public static function init(registry:SpriteRegistry):Void {
		glyphIds = [];
		for (id in registry.getAnim("FONT_ROW_0")) glyphIds.push(id);
		for (id in registry.getAnim("FONT_ROW_1")) glyphIds.push(id);
		frameCornerId = registry.get("FRAME_CORNER");
		frameEdgeHId  = registry.get("FRAME_EDGE_H");
		frameEdgeVId  = registry.get("FRAME_EDGE_V");
		menuTL = registry.get("FRAME_MENU_CORNER_TOP_LEFT");
		menuTR = registry.get("FRAME_MENU_CORNER_TOP_RIGHT");
		menuBL = registry.get("FRAME_MENU_CORNER_BOTTOM_LEFT");
		menuBR = registry.get("FRAME_MENU_CORNER_BOTTOM_RIGHT");
		menuET = registry.get("FRAME_MENU_EDGE_TOP");
		menuEB = registry.get("FRAME_MENU_EDGE_BOTTOM");
		menuEL = registry.get("FRAME_MENU_EDGE_LEFT");
		menuER = registry.get("FRAME_MENU_EDGE_RIGHT");
		menuFill = registry.get("FRAME_MENU_FILL");
	}

	public static function draw(msg:String, screen:Screen, x:Int, y:Int, col:Int) {
		for (i in 0...msg.length) {
			var code = msg.charCodeAt(i);
			if (code == null) continue;
			if (code >= "a".code && code <= "z".code) code -= UPPER_DELTA;
			var ix = charMap.get(code);
			if (ix != null) {
				screen.renderSpriteColored(x + i * 8, y, glyphIds[ix], col, 0);
			}
		}
	}

	public static function renderFrame(screen:Screen, title:String, x0:Int, y0:Int, x1:Int, y1:Int) {
		var frameCol = Color.get(-1, 1, 5, 445);
		var fillCol = Color.get(5, 5, 5, 5);
		for (y in y0...(y1 + 1)) {
			for (x in x0...(x1 + 1)) {
				if (x == x0 && y == y0)
					screen.renderSpriteColored(x * 8, y * 8, frameCornerId, frameCol, 0);
				else if (x == x1 && y == y0)
					screen.renderSpriteColored(x * 8, y * 8, frameCornerId, frameCol, 1);
				else if (x == x0 && y == y1)
					screen.renderSpriteColored(x * 8, y * 8, frameCornerId, frameCol, 2);
				else if (x == x1 && y == y1)
					screen.renderSpriteColored(x * 8, y * 8, frameCornerId, frameCol, 3);
				else if (y == y0)
					screen.renderSpriteColored(x * 8, y * 8, frameEdgeHId, frameCol, 0);
				else if (y == y1)
					screen.renderSpriteColored(x * 8, y * 8, frameEdgeHId, frameCol, 2);
				else if (x == x0)
					screen.renderSpriteColored(x * 8, y * 8, frameEdgeVId, frameCol, 0);
				else if (x == x1)
					screen.renderSpriteColored(x * 8, y * 8, frameEdgeVId, fillCol, 1);
				else
					screen.renderSpriteColored(x * 8, y * 8, frameEdgeVId, fillCol, 1);
			}
		}

		draw(title, screen, x0 * 8 + 8, y0 * 8, Color.get(5, 5, 5, 550));
	}
}
