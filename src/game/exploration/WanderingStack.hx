package game.exploration;

import game.combat.Army;

/**
 * A neutral creature stack standing on the adventure map. Stepping onto
 * its tile triggers combat; on victory the adventure-mode interaction
 * removes it. Rendering lives in game.render.MapObjectRenderer.
 */
class WanderingStack extends MapObject {
	public var army:Army;

	public function new(x:Int, y:Int, army:Army) {
		super(x, y);
		this.army = army;
		// Pathfinder treats this as passable; HeroMovementController
		// halts before stepping on it and signals combat.
		this.blocksMovement = true;
	}
}
