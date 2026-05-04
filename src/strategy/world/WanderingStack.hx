package strategy.world;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import strategy.army.Army;

/**
 * A neutral creature stack standing on the adventure map. Stepping onto its
 * tile triggers combat; on victory, the hero's adventure-mode interaction
 * system removes it.
 */
class WanderingStack extends MapObject {
	public var army:Army;

	public function new(x:Int, y:Int, army:Army) {
		super(x, y);
		this.army = army;
		// We mark it impassable; the pathfinder will refuse routing through,
		// but the click-to-move click handler treats arrival on the stack tile
		// as a "step into and fight" interaction.
		this.blocksMovement = true;
	}

	override public function render(screen:Screen, camX:Int, camY:Int):Void {
		var col = Color.get(-1, 511, 511, 511);
		var px = x * 16 - camX;
		var py = y * 16 - camY;
		// Placeholder visual: leading-stack creature letter + count.
		if (army.stacks.length > 0) {
			var s = army.stacks[0];
			Font.draw(s.creature.name.charAt(0), screen, px + 4, py + 1, col);
			Font.draw('${s.count}', screen, px, py + 9, col);
		}
	}
}
