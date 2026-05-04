package strategy.world;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;

/**
 * A one-shot resource pickup. Walking onto the tile transfers `amount`
 * of `kind` to the active player and removes the pile.
 */
class ResourcePile extends MapObject {
	public var kind:ResourceKind;
	public var amount:Int;

	public function new(x:Int, y:Int, kind:ResourceKind, amount:Int) {
		super(x, y);
		this.kind = kind;
		this.amount = amount;
		this.blocksMovement = false;
	}

	override public function render(screen:Screen, camX:Int, camY:Int):Void {
		var col = Color.get(-1, 553, 553, 552);
		var px = x * 16 - camX;
		var py = y * 16 - camY;
		Font.draw(kind.letter(), screen, px + 4, py + 1, col);
		Font.draw('${amount}', screen, px, py + 9, col);
	}
}
