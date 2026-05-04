package strategy.world;

import engine.gfx.Screen;

/**
 * Anything that occupies a tile and is not the terrain.
 * Heroes, towns, mines, resource piles, dwellings, artifacts, garrisons.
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

	public function render(screen:Screen, camX:Int, camY:Int):Void {}
}

// StartCombat variant deferred until Phase 10 introduces CombatRequest.
enum InteractionResult {
	None;
	Consumed;
	Captured;
}
