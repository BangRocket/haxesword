package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.level.Level;
import engine.level.tile.Tile;

class GrassTile extends Tile {
	public function new(id:Int) {
		super(id);
		connectsToGrass = true;
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		var col = Color.get(level.grassColor, level.grassColor, level.grassColor + 111, level.grassColor + 111);
		var transitionColor = Color.get(level.grassColor - 111, level.grassColor, level.grassColor + 111, level.dirtColor);

		var u = !level.getTile(x, y - 1).connectsToGrass;
		var d = !level.getTile(x, y + 1).connectsToGrass;
		var l = !level.getTile(x - 1, y).connectsToGrass;
		var r = !level.getTile(x + 1, y).connectsToGrass;

		if (!u && !l) {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, 0), col, 0);
		} else {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, (l ? 11 : 12) + (u ? 0 : 1) * 32), transitionColor, 0);
		}

		if (!u && !r) {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, 1), col, 0);
		} else {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, (r ? 13 : 12) + (u ? 0 : 1) * 32), transitionColor, 0);
		}

		if (!d && !l) {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, 2), col, 0);
		} else {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, (l ? 11 : 12) + (d ? 2 : 1) * 32), transitionColor, 0);
		}
		if (!d && !r) {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, 3), col, 0);
		} else {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, (r ? 13 : 12) + (d ? 2 : 1) * 32), transitionColor, 0);
		}
	}
}
