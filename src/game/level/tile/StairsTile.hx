package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.level.Level;
import engine.level.tile.Tile;

class StairsTile extends Tile {
	var leadsUp:Bool;

	public function new(id:Int, leadsUp:Bool) {
		super(id);
		this.leadsUp = leadsUp;
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		var color = Color.get(level.dirtColor, 0, level.sandColor, level.sandColor + 222);
		TerrainSprites.renderMeta(screen, x, y, TerrainSprites.stairs(leadsUp), new TerrainPalette(color));
	}
}
