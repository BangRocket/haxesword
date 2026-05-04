package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.level.Level;
import engine.level.tile.Tile;

class DirtTile extends Tile {
	public function new(id:Int) {
		super(id);
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		var col = Color.get(level.dirtColor, level.dirtColor, level.dirtColor - 111, level.dirtColor - 111);
		screen.renderSpriteColored(x * 16 + 0, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, 0), col, 0);
		screen.renderSpriteColored(x * 16 + 8, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, 1), col, 0);
		screen.renderSpriteColored(x * 16 + 0, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, 2), col, 0);
		screen.renderSpriteColored(x * 16 + 8, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, 3), col, 0);
	}
}
