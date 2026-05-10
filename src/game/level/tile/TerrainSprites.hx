package game.level.tile;

import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.gfx.SpriteRegistry;
import game.level.tile.TerrainMetaTile.TerrainMetaPart;
import haxe.Json;

class TerrainSprites {
	public static inline var WATER_VARIANT_COUNT = 2;
	public static var partW(default, null):Int = 8;
	public static var partH(default, null):Int = 8;
	public static var tileW(default, null):Int = 16;
	public static var tileH(default, null):Int = 16;

	public static var TILE_GRASS:SpriteId = SpriteId.NONE;

	static var WATER_CORNER_TL:SpriteId = SpriteId.NONE;
	static var WATER_CORNER_TR:SpriteId = SpriteId.NONE;
	static var WATER_CORNER_BL:SpriteId = SpriteId.NONE;
	static var WATER_CORNER_BR:SpriteId = SpriteId.NONE;
	static var WATER_EDGE_TOP:SpriteId = SpriteId.NONE;
	static var WATER_EDGE_BOTTOM:SpriteId = SpriteId.NONE;
	static var WATER_EDGE_LEFT:SpriteId = SpriteId.NONE;
	static var WATER_EDGE_RIGHT:SpriteId = SpriteId.NONE;
	static var waterVariants:Array<SpriteId> = [];

	static var metatiles:Map<String, TerrainMetaTile> = new Map();

	public static function init(registry:SpriteRegistry):Void {
		TILE_GRASS = registry.get("TILE_GRASS");

		var baseInfo = registry.lookup(registry.get("TERRAIN_BASE_TL"));
		partW = baseInfo.sheet.spriteW;
		partH = baseInfo.sheet.spriteH;
		tileW = partW * 2;
		tileH = partH * 2;

		WATER_CORNER_TL = registry.get("TERRAIN_WATER_CORNER_TL");
		WATER_CORNER_TR = registry.get("TERRAIN_WATER_CORNER_TR");
		WATER_CORNER_BL = registry.get("TERRAIN_WATER_CORNER_BL");
		WATER_CORNER_BR = registry.get("TERRAIN_WATER_CORNER_BR");
		WATER_EDGE_TOP = registry.get("TERRAIN_WATER_EDGE_TOP");
		WATER_EDGE_BOTTOM = registry.get("TERRAIN_WATER_EDGE_BOTTOM");
		WATER_EDGE_LEFT = registry.get("TERRAIN_WATER_EDGE_LEFT");
		WATER_EDGE_RIGHT = registry.get("TERRAIN_WATER_EDGE_RIGHT");
		waterVariants = [
			registry.get("TILE_WATER_1"),
			registry.get("TILE_WATER_2")
		];
		loadMetatiles(registry);
	}

	public static inline function waterVariant(index:Int):SpriteId {
		return waterVariants[index];
	}

	public static function renderCell(screen:Screen, tileX:Int, tileY:Int, cellX:Int, cellY:Int,
	                                  id:SpriteId, color:Int, flip:Int = 0):Void {
		var info = screen.spriteRegistry.lookup(id);
		var sw = info.sheet.spriteW;
		var sh = info.sheet.spriteH;
		screen.renderSpriteColored(tileX * tileW + cellX * sw, tileY * tileH + cellY * sh, id, color, flip);
	}

	public static function cellsWide(screen:Screen, id:SpriteId):Int {
		var sw = screen.spriteRegistry.lookup(id).sheet.spriteW;
		return Std.int(tileW / sw);
	}

	public static function cellsHigh(screen:Screen, id:SpriteId):Int {
		var sh = screen.spriteRegistry.lookup(id).sheet.spriteH;
		return Std.int(tileH / sh);
	}

	public static function renderMeta(screen:Screen, tileX:Int, tileY:Int, name:String, palette:TerrainPalette):Void {
		var m = metatiles.get(name);
		if (m == null) throw 'Unknown terrain metatile: $name';
		m.render(screen, tileX, tileY, palette);
	}

	public static function renderMetaAt(screen:Screen, pxX:Int, pxY:Int, name:String, palette:TerrainPalette):Void {
		var m = metatiles.get(name);
		if (m == null) throw 'Unknown terrain metatile: $name';
		m.renderAt(screen, pxX, pxY, palette);
	}

	static function loadMetatiles(registry:SpriteRegistry):Void {
		metatiles = new Map();
		var raw = hxd.Res.load("atlases/terrain.json").toText();
		var data:Dynamic = Json.parse(raw);
		if (data.metatiles == null) return;
		var defs:Dynamic = data.metatiles;
		for (name in Reflect.fields(defs)) {
			var def:Dynamic = Reflect.field(defs, name);
			var partsData:Array<Dynamic> = def.parts;
			var parts = [];
			for (p in partsData) {
				var id = registry.get(p.sprite);
				var info = registry.lookup(id);
				var px = p.cellX != null ? Std.int(p.cellX * info.sheet.spriteW) : Std.int(p.x);
				var py = p.cellY != null ? Std.int(p.cellY * info.sheet.spriteH) : Std.int(p.y);
				parts.push(new TerrainMetaPart(
					id,
					px,
					py,
					p.color != null ? p.color : "base",
					p.flip != null ? p.flip : 0
				));
			}
			metatiles.set(name, new TerrainMetaTile(name, parts));
		}
	}

	public static inline function waterCell(left:Bool, right:Bool, up:Bool, down:Bool, variant:Int):SpriteId {
		if (up) {
			if (left) return WATER_CORNER_TL;
			if (right) return WATER_CORNER_TR;
			return WATER_EDGE_TOP;
		}
		if (down) {
			if (left) return WATER_CORNER_BL;
			if (right) return WATER_CORNER_BR;
			return WATER_EDGE_BOTTOM;
		}
		if (left) return WATER_EDGE_LEFT;
		if (right) return WATER_EDGE_RIGHT;
		return waterVariant(variant);
	}

	public static inline function sandTopLeft(left:Bool, up:Bool):String {
		return left ? (up ? "SAND_TL_CORNER" : "SAND_TL_EDGE_LEFT") : "SAND_TL_EDGE_TOP";
	}

	public static inline function sandTopRight(right:Bool, up:Bool):String {
		return right ? (up ? "SAND_TR_CORNER" : "SAND_TR_EDGE_RIGHT") : "SAND_TR_EDGE_TOP";
	}

	public static inline function sandBottomLeft(left:Bool, down:Bool):String {
		return left ? (down ? "SAND_BL_CORNER" : "SAND_BL_EDGE_LEFT") : "SAND_BL_EDGE_BOTTOM";
	}

	public static inline function sandBottomRight(right:Bool, down:Bool):String {
		return right ? (down ? "SAND_BR_CORNER" : "SAND_BR_EDGE_RIGHT") : "SAND_BR_EDGE_BOTTOM";
	}

	public static inline function rockTopLeft(left:Bool, up:Bool):String {
		return left ? (up ? "ROCK_TL_CORNER" : "ROCK_TL_EDGE_LEFT") : "ROCK_TL_EDGE_TOP";
	}

	public static inline function rockTopRight(right:Bool, up:Bool):String {
		return right ? (up ? "ROCK_TR_CORNER" : "ROCK_TR_EDGE_RIGHT") : "ROCK_TR_EDGE_TOP";
	}

	public static inline function rockBottomLeft(left:Bool, down:Bool):String {
		return left ? (down ? "ROCK_BL_CORNER" : "ROCK_BL_EDGE_LEFT") : "ROCK_BL_EDGE_BOTTOM";
	}

	public static inline function rockBottomRight(right:Bool, down:Bool):String {
		return right ? (down ? "ROCK_BR_CORNER" : "ROCK_BR_EDGE_RIGHT") : "ROCK_BR_EDGE_BOTTOM";
	}

	public static inline function stairs(leadsUp:Bool):String {
		return leadsUp ? "STAIRS_UP" : "STAIRS_DOWN";
	}
}
