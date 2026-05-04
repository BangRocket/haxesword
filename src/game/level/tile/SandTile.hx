package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.level.Level;
import engine.level.tile.Tile;

class SandTile extends Tile {
	public function new(id:Int) {
		super(id);
		connectsToSand = true;
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		var col = Color.get(level.sandColor, level.sandColor, level.sandColor - 110, level.sandColor - 110);
		var transitionColor = Color.get(level.sandColor - 110, level.sandColor, level.sandColor - 110, level.dirtColor);

		var u = !level.getTile(x, y - 1).connectsToSand;
		var d = !level.getTile(x, y + 1).connectsToSand;
		var l = !level.getTile(x - 1, y).connectsToSand;
		var r = !level.getTile(x + 1, y).connectsToSand;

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
