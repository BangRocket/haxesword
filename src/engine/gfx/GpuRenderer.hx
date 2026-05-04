package engine.gfx;

import h2d.Bitmap;
import h2d.Tile as H2dTile;
import h2d.TileGroup;
import h3d.mat.Data.TextureFlags;
import h3d.mat.Texture;
import hxd.PixelFormat;
import hxd.Pixels;

class GpuRenderer {
	static inline var ATLAS_SIZE = 1024;
	static inline var TILE_SIZE = 8;
	static inline var TILES_PER_ROW = 128;
	static inline var MAX_SLOTS = 16384;

	var atlasPixels:Pixels;
	var atlasTexture:Texture;
	var atlasTile:H2dTile;
	var atlasDirty:Bool = false;
	var nextSlot:Int = 0;

	// Atlas-path cache: id -> flip -> tile
	var spriteCacheMap:haxe.ds.IntMap<haxe.ds.IntMap<H2dTile>>;
	// Colored-atlas cache: id -> colors -> flip -> tint -> tile
	var coloredSpriteCacheMap:haxe.ds.IntMap<haxe.ds.IntMap<haxe.ds.IntMap<haxe.ds.IntMap<H2dTile>>>>;

	public var tileGroup:TileGroup;
	// Phase 17: scratch h2d.Graphics layer for primitive shapes (minimap,
	// debug rects). Not part of the atlas pipeline; cleared each frame.
	public var primitives:h2d.Graphics;

	var overlayPixels:Pixels;
	var overlayTexture:Texture;
	public var overlayBitmap:Bitmap;
	var screenW:Int;
	var screenH:Int;

	static var DITHER:Array<Int> = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

	public function new(w:Int, h:Int, scene:h2d.Scene) {
		this.screenW = w;
		this.screenH = h;

		atlasPixels = Pixels.alloc(ATLAS_SIZE, ATLAS_SIZE, PixelFormat.RGBA);
		atlasTexture = new Texture(ATLAS_SIZE, ATLAS_SIZE, [TextureFlags.Dynamic], h3d.mat.Texture.nativeFormat);
		atlasTile = H2dTile.fromTexture(atlasTexture);

		spriteCacheMap = new haxe.ds.IntMap<haxe.ds.IntMap<H2dTile>>();
		coloredSpriteCacheMap = new haxe.ds.IntMap<haxe.ds.IntMap<haxe.ds.IntMap<haxe.ds.IntMap<H2dTile>>>>();

		tileGroup = new TileGroup(atlasTile, scene);
		tileGroup.smooth = false;

		primitives = new h2d.Graphics(scene);

		overlayPixels = Pixels.alloc(w, h, PixelFormat.RGBA);
		overlayTexture = new Texture(w, h, [TextureFlags.Dynamic], h3d.mat.Texture.nativeFormat);
		overlayBitmap = new Bitmap(H2dTile.fromTexture(overlayTexture), scene);
		overlayBitmap.smooth = false;
		overlayBitmap.visible = false;
	}

	public inline function beginFrame() {
		tileGroup.clear();
		primitives.clear();
	}

	public function fillRect(x:Int, y:Int, w:Int, h:Int, rgba:Int):Void {
		var a = ((rgba >>> 24) & 0xff) / 255;
		primitives.beginFill(rgba & 0xffffff, a);
		primitives.drawRect(x, y, w, h);
		primitives.endFill();
	}

	public function endFrame() {
		if (atlasDirty) {
			atlasTexture.uploadPixels(atlasPixels);
			atlasDirty = false;
		}
	}

	public function addSprite(xp:Int, yp:Int, registry:SpriteRegistry, id:SpriteId, flip:Int) {
		if (id.isNone()) return;
		var idInt:Int = id;
		var sub = spriteCacheMap.get(idInt);
		if (sub == null) {
			sub = new haxe.ds.IntMap<H2dTile>();
			spriteCacheMap.set(idInt, sub);
		}
		var tile = sub.get(flip);
		if (tile == null) {
			tile = renderCacheSprite(registry, id, flip);
			sub.set(flip, tile);
		}
		tileGroup.add(xp, yp, tile);
	}

	function renderCacheSprite(registry:SpriteRegistry, id:SpriteId, flip:Int):H2dTile {
		var info = registry.lookup(id);
		var atlasSheet = info.sheet;
		var src = atlasSheet.atlas.sheet;
		var sw = atlasSheet.spriteW;
		var sh = atlasSheet.spriteH;
		if (sw > TILE_SIZE || sh > TILE_SIZE) {
			throw 'GpuRenderer.addSprite: sprite ${sw}x${sh} exceeds slot ${TILE_SIZE}x${TILE_SIZE}; multi-slot blits not yet supported';
		}
		var srcOriginX = atlasSheet.pixelOffsetX + info.col * sw;
		var srcOriginY = atlasSheet.pixelOffsetY + info.row * sh;

		var palette = id.isPalette();
		var colors:Int = palette ? registry.palettes.get(id.getColorIndex()) : 0;

		if (nextSlot >= MAX_SLOTS) return atlasTile.sub(0, 0, sw, sh);
		var slot = nextSlot++;
		var ax = (slot % TILES_PER_ROW) * TILE_SIZE;
		var ay = Std.int(slot / TILES_PER_ROW) * TILE_SIZE;

		var mirrorX = (flip & 0x01) > 0;
		var mirrorY = (flip & 0x02) > 0;

		for (py in 0...TILE_SIZE) for (px in 0...TILE_SIZE) atlasPixels.setPixel(ax + px, ay + py, 0x00000000);

		for (py in 0...sh) {
			var ys = mirrorY ? (sh - 1 - py) : py;
			for (px in 0...sw) {
				var xs = mirrorX ? (sw - 1 - px) : px;
				var srcIdx = (srcOriginX + xs) + (srcOriginY + ys) * src.width;
				var rgba = src.rgbaPixels[srcIdx];
				var alpha = (rgba >>> 24) & 255;
				if (alpha == 0) continue;

				if (palette && src.grayscaleMask[srcIdx]) {
					var palIdx = (colors >> (src.pixels[srcIdx] * 8)) & 255;
					if (palIdx < 255) {
						atlasPixels.setPixel(ax + px, ay + py, Screen.palette[palIdx]);
					}
					continue;
				}

				atlasPixels.setPixel(ax + px, ay + py, rgba);
			}
		}

		atlasDirty = true;
		return atlasTile.sub(ax, ay, sw, sh);
	}

	public function addColoredSprite(xp:Int, yp:Int, registry:SpriteRegistry, id:SpriteId, colors:Int, flip:Int, tint:Int) {
		if (id.isNone()) return;
		var idInt:Int = id;
		var byColors = coloredSpriteCacheMap.get(idInt);
		if (byColors == null) {
			byColors = new haxe.ds.IntMap<haxe.ds.IntMap<haxe.ds.IntMap<H2dTile>>>();
			coloredSpriteCacheMap.set(idInt, byColors);
		}
		var byFlip = byColors.get(colors);
		if (byFlip == null) {
			byFlip = new haxe.ds.IntMap<haxe.ds.IntMap<H2dTile>>();
			byColors.set(colors, byFlip);
		}
		var byTint = byFlip.get(flip);
		if (byTint == null) {
			byTint = new haxe.ds.IntMap<H2dTile>();
			byFlip.set(flip, byTint);
		}
		var tile = byTint.get(tint);
		if (tile == null) {
			tile = renderCacheColoredSprite(registry, id, colors, flip, tint);
			byTint.set(tint, tile);
		}
		tileGroup.add(xp, yp, tile);
	}

	function renderCacheColoredSprite(registry:SpriteRegistry, id:SpriteId, colors:Int, flip:Int, tint:Int):H2dTile {
		var info = registry.lookup(id);
		var atlasSheet = info.sheet;
		var src = atlasSheet.atlas.sheet;
		var sw = atlasSheet.spriteW;
		var sh = atlasSheet.spriteH;
		if (sw > TILE_SIZE || sh > TILE_SIZE) {
			throw 'GpuRenderer.addColoredSprite: sprite ${sw}x${sh} exceeds slot ${TILE_SIZE}x${TILE_SIZE}';
		}
		var srcOriginX = atlasSheet.pixelOffsetX + info.col * sw;
		var srcOriginY = atlasSheet.pixelOffsetY + info.row * sh;

		if (nextSlot >= MAX_SLOTS) return atlasTile.sub(0, 0, sw, sh);
		var slot = nextSlot++;
		var ax = (slot % TILES_PER_ROW) * TILE_SIZE;
		var ay = Std.int(slot / TILES_PER_ROW) * TILE_SIZE;

		var mirrorX = (flip & 0x01) > 0;
		var mirrorY = (flip & 0x02) > 0;

		for (py in 0...TILE_SIZE) for (px in 0...TILE_SIZE) atlasPixels.setPixel(ax + px, ay + py, 0x00000000);

		for (py in 0...sh) {
			var ys = mirrorY ? (sh - 1 - py) : py;
			for (px in 0...sw) {
				var xs = mirrorX ? (sw - 1 - px) : px;
				var srcIdx = (srcOriginX + xs) + (srcOriginY + ys) * src.width;
				var rgba = src.rgbaPixels[srcIdx];
				var alpha = (rgba >>> 24) & 255;
				if (alpha == 0) continue;

				if (src.grayscaleMask[srcIdx]) {
					var palIdx = (colors >> (src.pixels[srcIdx] * 8)) & 255;
					if (palIdx < 255) {
						atlasPixels.setPixel(ax + px, ay + py, Screen.palette[palIdx]);
					}
					continue;
				}

				if (tint != 0) {
					var sr = (rgba >> 16) & 255;
					var sg = (rgba >> 8) & 255;
					var sb = rgba & 255;
					var tr = (tint >> 16) & 255;
					var tg = (tint >> 8) & 255;
					var tb = tint & 255;
					rgba = (alpha << 24) | (Std.int((sr * tr) / 255) << 16) | (Std.int((sg * tg) / 255) << 8) | Std.int((sb * tb) / 255);
				}

				atlasPixels.setPixel(ax + px, ay + py, rgba);
			}
		}

		atlasDirty = true;
		return atlasTile.sub(ax, ay, sw, sh);
	}

	public function buildOverlay(lightScreen:Screen, xa:Int, ya:Int) {
		var oLight = lightScreen.light;
		var oLightW = lightScreen.lightW;
		var bytes = overlayPixels.bytes;
		var black:Int = 0xFF000000;
		for (y in 0...screenH) {
			var ly = y >> 2;
			for (x in 0...screenW) {
				var lx = x >> 2;
				var bright = oLight[lx + ly * oLightW];
				var dark = Std.int(bright / 10) <= DITHER[((x + xa) & 3) + ((y + ya) & 3) * 4];
				bytes.setInt32((x + y * screenW) << 2, dark ? black : 0);
			}
		}
		overlayTexture.uploadPixels(overlayPixels);
		overlayBitmap.visible = true;
	}

	public function hideOverlay() {
		overlayBitmap.visible = false;
	}

	public function setScale(sx:Float, sy:Float) {
		tileGroup.scaleX = sx;
		tileGroup.scaleY = sy;
		overlayBitmap.scaleX = sx;
		overlayBitmap.scaleY = sy;
		primitives.scaleX = sx;
		primitives.scaleY = sy;
	}
}
