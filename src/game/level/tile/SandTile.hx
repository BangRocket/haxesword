package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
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
		var palette = new TerrainPalette(col, transitionColor);

		if (!u && !l) {
			TerrainSprites.renderMeta(screen, x, y, "BASE_TL", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.sandTopLeft(l, u), palette);
		}

		if (!u && !r) {
			TerrainSprites.renderMeta(screen, x, y, "BASE_TR", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.sandTopRight(r, u), palette);
		}

		if (!d && !l) {
			TerrainSprites.renderMeta(screen, x, y, "BASE_BL", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.sandBottomLeft(l, d), palette);
		}

		if (!d && !r) {
			TerrainSprites.renderMeta(screen, x, y, "BASE_BR", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.sandBottomRight(r, d), palette);
		}
	}
}
