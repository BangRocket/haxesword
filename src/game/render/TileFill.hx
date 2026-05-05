package game.render;

import engine.gfx.Screen;
import engine.gfx.SpriteId;

/**
 * Tile-fills a logical-pixel region with a grayscale-mask sprite,
 * stamping it every spriteW × spriteH pixels regardless of source
 * sprite size. Lets us swap grass between e.g. an 8x8 and a 4x4
 * sprite without rewriting every cell render.
 */
class TileFill {
	public static function fill(screen:Screen, x:Int, y:Int, w:Int, h:Int,
	                            id:SpriteId, color:Int, flip:Int = 0):Void {
		if (id.isNone() || screen.spriteRegistry == null) return;
		var info = screen.spriteRegistry.lookup(id);
		var sw = info.sheet.spriteW;
		var sh = info.sheet.spriteH;
		if (sw <= 0 || sh <= 0) return;
		var py = 0;
		while (py < h) {
			var px = 0;
			while (px < w) {
				screen.renderSpriteColored(x + px, y + py, id, color, flip);
				px += sw;
			}
			py += sh;
		}
	}
}
