package game.level.tile;

import engine.entity.Entity;
import engine.gfx.Color;
import engine.gfx.Screen;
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
		wRandom.setSeed((Std.int(Tile.tickCount / 10) + (Std.int(x / 2) + Std.int(y / 3)) * 4311) * 0x10001);

		var waterColor = Color.get(5, 5, 115, 115);
		var sandTransitionColor = Color.get(3, 5, level.sandColor - 111, level.sandColor);
		var terrainTransitionColor = Color.get(3, 5, level.dirtColor, level.grassColor);

		var isUpOpen = !level.getTile(x, y - 1).connectsToWater;
		var isDownOpen = !level.getTile(x, y + 1).connectsToWater;
		var isLeftOpen = !level.getTile(x - 1, y).connectsToWater;
		var isRightOpen = !level.getTile(x + 1, y).connectsToWater;

		var isUpSand = level.getTile(x, y - 1).connectsToSand;
		var isDownSand = level.getTile(x, y + 1).connectsToSand;
		var isLeftSand = level.getTile(x - 1, y).connectsToSand;
		var isRightSand = level.getTile(x + 1, y).connectsToSand;
		var sample = TerrainSprites.waterVariant(0);
		var cellsWide = TerrainSprites.cellsWide(screen, sample);
		var cellsHigh = TerrainSprites.cellsHigh(screen, sample);

		for (cy in 0...cellsHigh) {
			var upEdge = isUpOpen && cy == 0;
			var downEdge = isDownOpen && cy == cellsHigh - 1;
			for (cx in 0...cellsWide) {
				var leftEdge = isLeftOpen && cx == 0;
				var rightEdge = isRightOpen && cx == cellsWide - 1;
				var transition = upEdge || downEdge || leftEdge || rightEdge;
				var id = TerrainSprites.waterCell(leftEdge, rightEdge, upEdge, downEdge,
					wRandom.nextInt(TerrainSprites.WATER_VARIANT_COUNT));
				var currentWaterColor = if (!transition) waterColor
					else ((upEdge && isUpSand) || (downEdge && isDownSand) || (leftEdge && isLeftSand) || (rightEdge && isRightSand))
						? terrainTransitionColor
						: sandTransitionColor;
				TerrainSprites.renderCell(screen, x, y, cx, cy, id, currentWaterColor, 0);
			}
		}
	}

	override public function mayPass(level:Level, x:Int, y:Int, e:Entity):Bool {
		return false;
	}
}
