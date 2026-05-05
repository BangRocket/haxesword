package game.render;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.gfx.SpriteRegistry;

class MovementArrowRenderer {
	static var boundRegistry:SpriteRegistry = null;
	static var up:SpriteId = SpriteId.NONE;
	static var down:SpriteId = SpriteId.NONE;
	static var left:SpriteId = SpriteId.NONE;
	static var right:SpriteId = SpriteId.NONE;
	static var tinyUp:SpriteId = SpriteId.NONE;
	static var tinyDown:SpriteId = SpriteId.NONE;
	static var tinyLeft:SpriteId = SpriteId.NONE;
	static var tinyRight:SpriteId = SpriteId.NONE;

	static function bind(registry:SpriteRegistry):Void {
		if (registry == null || registry == boundRegistry) return;
		boundRegistry = registry;
		up = registry.get("TARGET_ARROW_UP");
		down = registry.get("TARGET_ARROW_DOWN");
		left = registry.get("TARGET_ARROW_LEFT");
		right = registry.get("TARGET_ARROW_RIGHT");
		tinyUp = registry.get("TARGET_ARROW_TINY_UP");
		tinyDown = registry.get("TARGET_ARROW_TINY_DOWN");
		tinyLeft = registry.get("TARGET_ARROW_TINY_LEFT");
		tinyRight = registry.get("TARGET_ARROW_TINY_RIGHT");
	}

	public static inline function defaultColor():Int {
		return Color.get(-1, 252, 252, 252);
	}

	public static function renderInCell(screen:Screen, x:Int, y:Int, cellW:Int, cellH:Int,
	                                    dx:Int, dy:Int, color:Int, small:Bool = true):Void {
		if (screen.spriteRegistry == null || (dx == 0 && dy == 0)) return;
		bind(screen.spriteRegistry);
		if (dx != 0 && dy != 0) {
			renderCardinal(screen, x, y, cellW, cellH, sign(dx), 0, color, true);
			renderCardinal(screen, x, y, cellW, cellH, 0, sign(dy), color, true);
			return;
		}
		renderCardinal(screen, x, y, cellW, cellH, sign(dx), sign(dy), color, small);
	}

	static function renderCardinal(screen:Screen, x:Int, y:Int, cellW:Int, cellH:Int,
	                               dx:Int, dy:Int, color:Int, small:Bool):Void {
		var id = arrow(dx, dy, small);
		if (id.isNone()) return;
		var info = screen.spriteRegistry.lookup(id);
		var px = x + Std.int((cellW - info.sheet.spriteW) / 2);
		var py = y + Std.int((cellH - info.sheet.spriteH) / 2);
		screen.renderSpriteColored(px, py, id, color, 0);
	}

	static inline function arrow(dx:Int, dy:Int, small:Bool):SpriteId {
		if (dy < 0) return small ? tinyUp : up;
		if (dy > 0) return small ? tinyDown : down;
		if (dx < 0) return small ? tinyLeft : left;
		if (dx > 0) return small ? tinyRight : right;
		return SpriteId.NONE;
	}

	static inline function sign(v:Int):Int {
		return v < 0 ? -1 : (v > 0 ? 1 : 0);
	}
}
