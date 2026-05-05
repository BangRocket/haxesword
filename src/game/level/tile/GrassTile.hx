package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.level.Level;
import engine.level.tile.Tile;
import game.render.TileFill;

class GrassTile extends Tile {
	public function new(id:Int) {
		super(id);
		connectsToGrass = true;
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		var col = Color.get(level.grassColor, level.grassColor, level.grassColor + 111, level.grassColor + 111);
		// Tile-fill the 16x16 cell with the grass sprite. The old per-edge
		// transition math assumed a fixed 8x8 source layout; once grass moves
		// (e.g. into a 4x4 sheet) those neighbour indices no longer point at
		// valid art, so we drop the transitions and just stamp the sprite.
		// Edge blending can come back as a dedicated atlas declaration later.
		TileFill.fill(screen, x * TerrainSprites.tileW, y * TerrainSprites.tileH,
			TerrainSprites.tileW, TerrainSprites.tileH, Tile.grass.spriteId, col);
	}
}
