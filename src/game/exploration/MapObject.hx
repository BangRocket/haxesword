package game.exploration;

/**
 * Anything that occupies a tile and is not the terrain.
 * Heroes, towns, mines, resource piles, dwellings, artifacts, garrisons.
 *
 * MapObject is pure state: presentation lives in
 * game.render.MapObjectRenderer.
 */
class MapObject {
	public var x:Int;
	public var y:Int;
	public var mapIdx:Int = 0;
	public var owner:Int;
	public var blocksMovement:Bool;

	public function new(x:Int, y:Int) {
		this.x = x;
		this.y = y;
		this.owner = -1;
		this.blocksMovement = true;
	}
}

// StartCombat variant deferred until Phase 10 introduces CombatRequest.
enum InteractionResult {
	None;
	Consumed;
	Captured;
}
