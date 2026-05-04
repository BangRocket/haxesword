package game.exploration;

/**
 * A one-shot resource pickup. Walking onto the tile transfers `amount`
 * of `kind` to the active player and removes the pile. Rendering lives
 * in game.render.MapObjectRenderer.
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
}
