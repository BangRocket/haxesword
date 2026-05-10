package game.level.tile;

import engine.gfx.Screen;
import engine.gfx.SpriteId;

class TerrainMetaPart {
	public var id:SpriteId;
	public var x:Int;
	public var y:Int;
	public var colorSlot:String;
	public var flip:Int;

	public function new(id:SpriteId, x:Int, y:Int, colorSlot:String, flip:Int = 0) {
		this.id = id;
		this.x = x;
		this.y = y;
		this.colorSlot = colorSlot;
		this.flip = flip;
	}
}

class TerrainMetaTile {
	public var name:String;
	public var parts:Array<TerrainMetaPart>;

	public function new(name:String, parts:Array<TerrainMetaPart>) {
		this.name = name;
		this.parts = parts;
	}

	public function render(screen:Screen, tileX:Int, tileY:Int, palette:TerrainPalette):Void {
		renderAt(screen, tileX * TerrainSprites.tileW, tileY * TerrainSprites.tileH, palette);
	}

	/**
	 * Render the metatile at an arbitrary pixel anchor (for non-tile-grid
	 * callers like the battle scene, whose ORIGIN_X/Y aren't tile-aligned).
	 */
	public function renderAt(screen:Screen, pxX:Int, pxY:Int, palette:TerrainPalette):Void {
		for (part in parts) {
			screen.renderSpriteColored(pxX + part.x, pxY + part.y, part.id, palette.color(part.colorSlot), part.flip);
		}
	}
}
