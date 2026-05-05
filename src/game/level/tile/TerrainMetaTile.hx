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
		var ox = tileX * TerrainSprites.tileW;
		var oy = tileY * TerrainSprites.tileH;
		for (part in parts) {
			screen.renderSpriteColored(ox + part.x, oy + part.y, part.id, palette.color(part.colorSlot), part.flip);
		}
	}
}
