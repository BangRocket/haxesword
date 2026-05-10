package engine.gfx;

import haxe.ds.Vector;

class Screen {
	public var xOffset:Int;
	public var yOffset:Int;

	public static inline var BIT_MIRROR_X = 0x01;
	public static inline var BIT_MIRROR_Y = 0x02;
	public static inline var LIGHT_SCALE = 4;

	public var w:Int;
	public var h:Int;
	public var pixels:Array<Int>;
	public var light:Vector<Int>;
	public var lightW:Int;
	public var lightH:Int;

	public static var palette:Array<Int> = [];

	public static function initPalette() {
		if (palette.length > 0) return;
		var pp = 0;
		for (r in 0...6) {
			for (g in 0...6) {
				for (b in 0...6) {
					var rr = Std.int(r * 255 / 5);
					var gg = Std.int(g * 255 / 5);
					var bb = Std.int(b * 255 / 5);
					var mid = Std.int((rr * 30 + gg * 59 + bb * 11) / 100);
					var r1 = Std.int(((rr + mid) / 2) * 230 / 255 + 10);
					var g1 = Std.int(((gg + mid) / 2) * 230 / 255 + 10);
					var b1 = Std.int(((bb + mid) / 2) * 230 / 255 + 10);
					palette[pp++] = 0xff000000 | (r1 << 16) | (g1 << 8) | b1;
				}
			}
		}
	}

	public var gpu:GpuRenderer;
	public var spriteRegistry:SpriteRegistry;

	public function new(w:Int, h:Int) {
		this.w = w;
		this.h = h;
		lightW = (w + LIGHT_SCALE - 1) >> 2;
		lightH = (h + LIGHT_SCALE - 1) >> 2;
		pixels = [];
		light = new Vector<Int>(lightW * lightH);
		for (i in 0...w * h) {
			pixels.push(0xFF000000);
		}
	}

	public function fillRect(x:Int, y:Int, w:Int, h:Int, rgba:Int):Void {
		if (gpu != null) gpu.fillRect(x, y, w, h, rgba);
	}

	public function clear(color:Int) {
		var rgba = color == 0 ? 0xFF000000 : color;
		var n = pixels.length;
		for (i in 0...n) {
			pixels[i] = rgba;
		}
	}

	public function clearLight(brightness:Int) {
		for (i in 0...light.length) {
			light[i] = brightness;
		}
	}

	public function renderSprite(xp:Int, yp:Int, id:SpriteId, flip:Int = 0):Void {
		if (id.isNone() || spriteRegistry == null) return;

		xp -= xOffset;
		yp -= yOffset;

		if (gpu != null) {
			gpu.addSprite(xp, yp, spriteRegistry, id, flip);
			return;
		}

		var info = spriteRegistry.lookup(id);
		var atlasSheet = info.sheet;
		var src = atlasSheet.atlas.sheet;
		var sw = atlasSheet.spriteW;
		var sh = atlasSheet.spriteH;
		var srcOriginX = atlasSheet.pixelOffsetX + info.col * sw;
		var srcOriginY = atlasSheet.pixelOffsetY + info.row * sh;

		var palette = id.isPalette();
		var colors:Int = 0;
		if (palette) {
			colors = spriteRegistry.palettes.get(id.getColorIndex());
		}

		var mirrorX = (flip & BIT_MIRROR_X) > 0;
		var mirrorY = (flip & BIT_MIRROR_Y) > 0;

		for (y in 0...sh) {
			var ys = mirrorY ? (sh - 1 - y) : y;
			var dy = y + yp;
			if (dy < 0 || dy >= h) continue;
			for (x in 0...sw) {
				var dx = x + xp;
				if (dx < 0 || dx >= w) continue;
				var xs = mirrorX ? (sw - 1 - x) : x;
				var srcIdx = (srcOriginX + xs) + (srcOriginY + ys) * src.width;
				var rgba = src.rgbaPixels[srcIdx];
				var alpha = (rgba >>> 24) & 255;
				if (alpha == 0) continue;

				if (palette && src.grayscaleMask[srcIdx]) {
					var palIdx = (colors >> (src.pixels[srcIdx] * 8)) & 255;
					if (palIdx < 255) {
						blendPixel(dx + dy * w, (alpha << 24) | (Screen.palette[palIdx] & 0xffffff), alpha);
					}
					continue;
				}

				var dst = dx + dy * w;
				blendPixel(dst, rgba, alpha);
			}
		}
	}

	public function renderSpriteColored(xp:Int, yp:Int, id:SpriteId, colors:Int, flip:Int = 0, tint:Int = 0):Void {
		if (id.isNone() || spriteRegistry == null) return;

		xp -= xOffset;
		yp -= yOffset;

		if (gpu != null) {
			gpu.addColoredSprite(xp, yp, spriteRegistry, id, colors, flip, tint);
			return;
		}

		var info = spriteRegistry.lookup(id);
		var atlasSheet = info.sheet;
		var src = atlasSheet.atlas.sheet;
		var sw = atlasSheet.spriteW;
		var sh = atlasSheet.spriteH;
		var srcOriginX = atlasSheet.pixelOffsetX + info.col * sw;
		var srcOriginY = atlasSheet.pixelOffsetY + info.row * sh;

		var mirrorX = (flip & BIT_MIRROR_X) > 0;
		var mirrorY = (flip & BIT_MIRROR_Y) > 0;

		for (y in 0...sh) {
			var ys = mirrorY ? (sh - 1 - y) : y;
			var dy = y + yp;
			if (dy < 0 || dy >= h) continue;
			for (x in 0...sw) {
				var dx = x + xp;
				if (dx < 0 || dx >= w) continue;
				var xs = mirrorX ? (sw - 1 - x) : x;
				var srcIdx = (srcOriginX + xs) + (srcOriginY + ys) * src.width;
				var rgba = src.rgbaPixels[srcIdx];
				var alpha = (rgba >>> 24) & 255;
				if (alpha == 0) continue;

				if (src.grayscaleMask[srcIdx]) {
					var palIdx = (colors >> (src.pixels[srcIdx] * 8)) & 255;
					if (palIdx < 255) {
						blendPixel(dx + dy * w, (alpha << 24) | (Screen.palette[palIdx] & 0xffffff), alpha);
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

				blendPixel(dx + dy * w, rgba, alpha);
			}
		}
	}

	inline function blendPixel(dst:Int, rgba:Int, alpha:Int):Void {
		if (alpha == 255) {
			pixels[dst] = rgba;
			return;
		}
		var dstRgba = pixels[dst];
		var dstR = (dstRgba >> 16) & 255;
		var dstG = (dstRgba >> 8) & 255;
		var dstB = dstRgba & 255;
		var invA = 255 - alpha;
		var srcR = (rgba >> 16) & 255;
		var srcG = (rgba >> 8) & 255;
		var srcB = rgba & 255;
		var outR = Std.int((srcR * alpha + dstR * invA) / 255);
		var outG = Std.int((srcG * alpha + dstG * invA) / 255);
		var outB = Std.int((srcB * alpha + dstB * invA) / 255);
		pixels[dst] = 0xFF000000 | (outR << 16) | (outG << 8) | outB;
	}

	public inline function setOffset(xOffset:Int, yOffset:Int) {
		this.xOffset = xOffset;
		this.yOffset = yOffset;
	}

	var dither:Array<Int> = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

	public function overlay(screen2:Screen, xa:Int, ya:Int) {
		if (gpu != null) {
			gpu.buildOverlay(screen2, xa, ya);
			return;
		}
		var oLight = screen2.light;
		var oLightW = screen2.lightW;
		var i = 0;
		for (y in 0...h) {
			var ly = y >> 2;
			for (x in 0...w) {
				var lx = x >> 2;
				if (Std.int(oLight[lx + ly * oLightW] / 10) <= dither[((x + xa) & 3) + ((y + ya) & 3) * 4]) {
					pixels[i] = 0xFF000000;
				}
				i++;
			}
		}
	}

	public function renderLight(x:Int, y:Int, r:Int) {
		x -= xOffset;
		y -= yOffset;
		var lx = x >> 2;
		var ly = y >> 2;
		var lr = (r + LIGHT_SCALE - 1) >> 2;
		var x0 = lx - lr;
		var x1 = lx + lr;
		var y0 = ly - lr;
		var y1 = ly + lr;

		if (x0 < 0) x0 = 0;
		if (y0 < 0) y0 = 0;
		if (x1 > lightW) x1 = lightW;
		if (y1 > lightH) y1 = lightH;
		var rSq = lr * lr;
		for (yy in y0...y1) {
			var yd = yy - ly;
			yd = yd * yd;
			for (xx in x0...x1) {
				var xd = xx - lx;
				var dist = xd * xd + yd;
				if (dist <= rSq) {
					var br = 255 - Std.int(dist * 255 / rSq);
					var idx = xx + yy * lightW;
					if (light[idx] < br) {
						light[idx] = br;
					}
				}
			}
		}
	}
}
