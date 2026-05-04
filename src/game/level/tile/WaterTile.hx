package game.level.tile;

import engine.entity.Entity;
import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.level.Level;
import engine.level.tile.Tile;
import engine.utils.Random;

class WaterTile extends Tile {
	var wRandom:Random = new Random();

	public function new(id:Int) {
		super(id);
		connectsToWater = true;
	}

	override public function render(screen:Screen, level:Level, x:Int, y:Int) {
		wRandom.setSeed((Tile.tickCount + (Std.int(x / 2) + Std.int(y / 3)) * 4311) * 0x10001);

		var col = Color.get(5, 5, 115, 115);
		var transitionColor1 = Color.get(3, 5, level.sandColor - 111, level.sandColor);
		var transitionColor2 = Color.get(3, 5, level.dirtColor, level.grassColor);

		var u = !level.getTile(x, y - 1).connectsToWater;
		var d = !level.getTile(x, y + 1).connectsToWater;
		var l = !level.getTile(x - 1, y).connectsToWater;
		var r = !level.getTile(x + 1, y).connectsToWater;

		var su = level.getTile(x, y - 1).connectsToSand;
		var sd = level.getTile(x, y + 1).connectsToSand;
		var sl = level.getTile(x - 1, y).connectsToSand;
		var sr = level.getTile(x + 1, y).connectsToSand;

		if (!u && !l) {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, wRandom.nextInt(4)), col, wRandom.nextInt(4));
		} else {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, (l ? 14 : 15) + (u ? 0 : 1) * 32), (su || sl) ? transitionColor2 : transitionColor1, 0);
		}
		if (!u && !r) {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, wRandom.nextInt(4)), col, wRandom.nextInt(4));
		} else {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, (r ? 16 : 15) + (u ? 0 : 1) * 32), (su || sr) ? transitionColor2 : transitionColor1, 0);
		}
		if (!d && !l) {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, wRandom.nextInt(4)), col, wRandom.nextInt(4));
		} else {
			screen.renderSpriteColored(x * 16 + 0, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, (l ? 14 : 15) + (d ? 2 : 1) * 32), (sd || sl) ? transitionColor2 : transitionColor1, 0);
		}
		if (!d && !r) {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, wRandom.nextInt(4)), col, wRandom.nextInt(4));
		} else {
			screen.renderSpriteColored(x * 16 + 8, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, (r ? 16 : 15) + (d ? 2 : 1) * 32), (sd || sr) ? transitionColor2 : transitionColor1, 0);
		}
	}

	override public function mayPass(level:Level, x:Int, y:Int, e:Entity):Bool {
		return false;
	}
}
