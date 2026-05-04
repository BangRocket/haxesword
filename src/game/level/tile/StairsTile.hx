package game.level.tile;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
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
		var xt = leadsUp ? 0 : 2;

		screen.renderSpriteColored(x * 16 + 0, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, xt + 2 * 32),     color, 0);
		screen.renderSpriteColored(x * 16 + 8, y * 16 + 0, SpriteId.packAddress(Tile.terrainSheetIdx, xt + 1 + 2 * 32), color, 0);
		screen.renderSpriteColored(x * 16 + 0, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, xt + 3 * 32),     color, 0);
		screen.renderSpriteColored(x * 16 + 8, y * 16 + 8, SpriteId.packAddress(Tile.terrainSheetIdx, xt + 1 + 3 * 32), color, 0);
	}
}
