package game;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;

/**
 * Shared styling helpers for the orange-on-brown chrome used by both
 * the strategic-mode HUD and the in-battle panels.
 */
class Chrome {
	public static inline var BG_DARK   = 0xFF2A1810;
	public static inline var BG_PANEL  = 0xFF3A2820;
	public static inline var BORDER    = 0xFFD67000;
	public static inline var BAR_BG    = 0xFF1A1008;

	public static inline var BAR_HEALTH = 0xFFE04050;
	public static inline var BAR_MANA   = 0xFF4080E0;
	public static inline var BAR_ATTACK = 0xFFE07020;
	public static inline var BAR_DEFEND = 0xFF888888;

	/**
	 * Cheap 1-pixel-line panel — for small chrome sub-elements (buttons,
	 * portrait frame, etc.) where 8×8 corner sprites would consume too
	 * much of the rectangle.
	 */
	public static function drawPanel(screen:Screen, x:Int, y:Int, w:Int, h:Int):Void {
		screen.fillRect(x, y, w, h, BG_PANEL);
		screen.fillRect(x,         y,         w, 1, BORDER);
		screen.fillRect(x,         y + h - 1, w, 1, BORDER);
		screen.fillRect(x,         y,         1, h, BORDER);
		screen.fillRect(x + w - 1, y,         1, h, BORDER);
	}

	/**
	 * Sprite-based framed panel using FRAME_CORNER and FRAME_EDGE_*
	 * from `ui.json`. Coordinates are pixel-space and assumed to be
	 * 8-aligned; w and h must be multiples of 8 and at least 16.
	 */
	public static function drawFramedPanel(screen:Screen, x:Int, y:Int, w:Int, h:Int, ?frameCol:Int):Void {
		screen.fillRect(x, y, w, h, BG_PANEL);
		if (Font.frameCornerId.isNone()) return;
		// Palette slot 3 (last arg) holds the bright color — sprite pixels
		// at palette index 3 take this tint. Slots 1 and 2 are the shadow
		// tones for outline-style frames.
		var col = (frameCol == null) ? Color.get(-1, 210, 320, 540) : frameCol;
		var x1 = x + w - 8;
		var y1 = y + h - 8;
		// Corners (flip codes 0=tl, 1=tr, 2=bl, 3=br).
		screen.renderSpriteColored(x,  y,  Font.frameCornerId, col, 0);
		screen.renderSpriteColored(x1, y,  Font.frameCornerId, col, 1);
		screen.renderSpriteColored(x,  y1, Font.frameCornerId, col, 2);
		screen.renderSpriteColored(x1, y1, Font.frameCornerId, col, 3);
		// Top and bottom edges.
		var ex = x + 8;
		while (ex < x1) {
			screen.renderSpriteColored(ex, y,  Font.frameEdgeHId, col, 0);
			screen.renderSpriteColored(ex, y1, Font.frameEdgeHId, col, 2);
			ex += 8;
		}
		// Left and right edges.
		var ey = y + 8;
		while (ey < y1) {
			screen.renderSpriteColored(x,  ey, Font.frameEdgeVId, col, 0);
			screen.renderSpriteColored(x1, ey, Font.frameEdgeVId, col, 1);
			ey += 8;
		}
	}

	public static inline var MENU_TILE = 16;

	/**
	 * 9-slice frame using the FRAME_MENU_* sprites: 4 distinct corners,
	 * 4 distinct edges, and a fill tile for the interior. Both `w` and `h`
	 * must be multiples of 16 and at least 32. Same skin used by the
	 * in-battle dropdown menu, so the chrome panels and menu read as a set.
	 */
	public static function drawMenuPanel(screen:Screen, x:Int, y:Int, w:Int, h:Int, ?frameCol:Int):Void {
		if (Font.menuTL.isNone()) return;
		var col = (frameCol == null) ? Color.get(-1, 210, 320, 540) : frameCol;
		var x1 = x + w - MENU_TILE;
		var y1 = y + h - MENU_TILE;
		// Corners.
		screen.renderSpriteColored(x,  y,  Font.menuTL, col, 0);
		screen.renderSpriteColored(x1, y,  Font.menuTR, col, 0);
		screen.renderSpriteColored(x,  y1, Font.menuBL, col, 0);
		screen.renderSpriteColored(x1, y1, Font.menuBR, col, 0);
		// Top + bottom edges.
		var ex = x + MENU_TILE;
		while (ex < x1) {
			screen.renderSpriteColored(ex, y,  Font.menuET, col, 0);
			screen.renderSpriteColored(ex, y1, Font.menuEB, col, 0);
			ex += MENU_TILE;
		}
		// Left + right edges.
		var ey = y + MENU_TILE;
		while (ey < y1) {
			screen.renderSpriteColored(x,  ey, Font.menuEL, col, 0);
			screen.renderSpriteColored(x1, ey, Font.menuER, col, 0);
			ey += MENU_TILE;
		}
		// Center fill (only if there's an interior; for 32-tall strips the
		// corners stack flush so this loop runs zero times).
		var fy = y + MENU_TILE;
		while (fy < y1) {
			var fx = x + MENU_TILE;
			while (fx < x1) {
				screen.renderSpriteColored(fx, fy, Font.menuFill, col, 0);
				fx += MENU_TILE;
			}
			fy += MENU_TILE;
		}
	}

	public static function drawBar(screen:Screen, x:Int, y:Int, w:Int, h:Int, fillPct:Float, fillCol:Int):Void {
		screen.fillRect(x, y, w, h, BAR_BG);
		var clamped = fillPct < 0 ? 0.0 : (fillPct > 1 ? 1.0 : fillPct);
		var fillW = Std.int(w * clamped);
		if (fillW > 0) screen.fillRect(x, y, fillW, h, fillCol);
	}
}
