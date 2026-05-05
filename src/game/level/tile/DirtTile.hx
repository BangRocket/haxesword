package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.level.Level;
import engine.level.tile.Tile;

class DirtTile extends Tile {
	public function new(id:Int) {
		super(id);
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		var col = Color.get(level.dirtColor, level.dirtColor, level.dirtColor - 111, level.dirtColor - 111);
		TerrainSprites.renderMeta(screen, x, y, "BASE_FULL", new TerrainPalette(col));
	}
}
