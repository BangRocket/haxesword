package game.exploration;

/**
 * A captureable resource mine. Walking onto the tile sets `owner` to the
 * active player and credits `dailyYield` to that player's daily income.
 * If a `guard` is set the visit triggers combat first; defaults to no
 * guard. Rendering lives in game.render.MapObjectRenderer.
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
}
