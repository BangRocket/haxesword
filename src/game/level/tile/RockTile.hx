package game.level.tile;

import engine.entity.Entity;
import engine.gfx.Color;
import engine.gfx.Screen;
import engine.level.Level;
import engine.level.tile.Tile;

class RockTile extends Tile {
	public function new(id:Int) {
		super(id);
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		var col = Color.get(444, 444, 333, 333);
		var transitionColor = Color.get(111, 444, 555, level.dirtColor);

		var u = level.getTile(x, y - 1) != this;
		var d = level.getTile(x, y + 1) != this;
		var l = level.getTile(x - 1, y) != this;
		var r = level.getTile(x + 1, y) != this;

		var ul = level.getTile(x - 1, y - 1) != this;
		var dl = level.getTile(x - 1, y + 1) != this;
		var ur = level.getTile(x + 1, y - 1) != this;
		var dr = level.getTile(x + 1, y + 1) != this;
		var palette = new TerrainPalette(col, transitionColor);

		if (!u && !l) {
			if (!ul)
				TerrainSprites.renderMeta(screen, x, y, "BASE_TL", palette);
			else
				TerrainSprites.renderMeta(screen, x, y, "ROCK_INNER_TL", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.rockTopLeft(l, u), palette);
		}

		if (!u && !r) {
			if (!ur)
				TerrainSprites.renderMeta(screen, x, y, "BASE_TR", palette);
			else
				TerrainSprites.renderMeta(screen, x, y, "ROCK_INNER_TR", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.rockTopRight(r, u), palette);
		}

		if (!d && !l) {
			if (!dl)
				TerrainSprites.renderMeta(screen, x, y, "BASE_BL", palette);
			else
				TerrainSprites.renderMeta(screen, x, y, "ROCK_INNER_BL", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.rockBottomLeft(l, d), palette);
		}
		if (!d && !r) {
			if (!dr)
				TerrainSprites.renderMeta(screen, x, y, "BASE_BR", palette);
			else
				TerrainSprites.renderMeta(screen, x, y, "ROCK_INNER_BR", palette);
		} else {
			TerrainSprites.renderMeta(screen, x, y, TerrainSprites.rockBottomRight(r, d), palette);
		}
	}

	override public function mayPass(level:Level, x:Int, y:Int, e:Entity):Bool {
		return false;
	}
}
