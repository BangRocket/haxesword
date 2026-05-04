package strategy.world;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;

/**
 * A captureable resource mine. Walking onto the tile sets `owner` to the
 * active player and credits `dailyYield` to that player's daily income.
 * If `guard` is set the visit triggers combat first; defaults to no guard.
 */
class Mine extends MapObject {
	public var kind:ResourceKind;
	public var dailyYield:Int;

	public function new(x:Int, y:Int, kind:ResourceKind, dailyYield:Int, owner:Int = -1) {
		super(x, y);
		this.kind = kind;
		this.dailyYield = dailyYield;
		this.owner = owner;
		this.blocksMovement = false;
	}

	override public function render(screen:Screen, camX:Int, camY:Int):Void {
		// Bordered "M" + kind letter; tint reflects ownership.
		var ownedCol     = Color.get(-1, 252, 252, 252);
		var unclaimedCol = Color.get(-1, 555, 555, 444);
		var enemyCol     = Color.get(-1, 511, 511, 511);
		var col = owner < 0 ? unclaimedCol : (owner == 0 ? ownedCol : enemyCol);
		var px = x * 16 - camX;
		var py = y * 16 - camY;
		Font.draw(kind.letter(), screen, px + 4, py + 1, col);
		Font.draw("M", screen, px + 4, py + 9, col);
	}
}
