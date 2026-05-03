# SpriteId v2 Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Extend `SpriteId` to carry a palette/RGBA mode flag and (when palette) a color index, add a `PaletteRegistry`, extend `AtlasLoader`, and add a new atlas-driven render path on `Screen` that coexists with the legacy magic-number renderer. End state: one sprite is provably rendering through the new path; legacy path is untouched.

**Architecture:**
- `SpriteId` stays a 32-bit `abstract Int`. New layout: `[mode:1][color:9][sheet:6][sprite:16]`.
- `PaletteRegistry` maps a 9-bit index to a packed 4-subcolor `Int` in the existing `Color.get` format — reuses the existing palette blit pipeline unchanged.
- `Screen.renderSprite(x, y, id, flip)` decodes the id, looks up the source `AtlasSheet` and palette, and blits using the same per-pixel logic as the legacy `Screen.render` (palette branch for grayscale source pixels, RGBA passthrough otherwise).
- The legacy `Screen.render(xp, yp, tile, colors, bits, ...)` is not modified. Both paths coexist; nothing in the live game switches over in this plan.

**Tech Stack:** Haxe / Heaps / HashLink. Build: `haxe build.hxml` produces `haxecraft.hl`. No test framework — verification is compile + visual confirm of the smoke render.

---

## File Structure

**Create:**
- `src/engine/gfx/PaletteRegistry.hx` — named palette table (index → packed colors:Int)

**Modify:**
- `src/engine/gfx/SpriteId.hx` — new bit layout, builders, accessors
- `src/engine/gfx/SpriteRegistry.hx` — own a `PaletteRegistry`; updated `defineSprite` / `lookup` for new layout; new `definePalette`
- `src/engine/gfx/AtlasLoader.hx` — parse `palettes` block; honor sprite-level `color` / `rgba` fields
- `src/engine/gfx/Screen.hx` — new `renderSprite(x, y, id, flip)` method
- `res/atlases/test.json` — add `palettes` block, attach `color` to a sprite
- `src/game/Game.hx` — register the palette via the loader, draw `TEST_TILE_A` via `renderSprite` to prove the path

---

### Task 1: SpriteId v2 — bit layout, builders, accessors

**Files:**
- Modify: `src/engine/gfx/SpriteId.hx`

Layout (32 bits):
- bit 31: mode (0 = RGBA, 1 = palette)
- bits 22..30 (9): color index — palette mode only
- bits 16..21 (6): sheet index (max 64 sheets)
- bits 0..15 (16): sprite index within sheet

`NONE = -1` is preserved as a sentinel; never destructure a `NONE` id.

- [ ] **Step 1: Replace SpriteId with v2**

```haxe
package engine.gfx;

abstract SpriteId(Int) from Int to Int {
	public inline function new(v:Int) this = v;

	static inline var SHEET_BITS = 6;
	static inline var SPRITE_BITS = 16;
	static inline var COLOR_BITS = 9;

	static inline var SPRITE_MASK = 0xFFFF;
	static inline var SHEET_MASK = 0x3F;
	static inline var COLOR_MASK = 0x1FF;

	static inline var SHEET_SHIFT = 16;
	static inline var COLOR_SHIFT = 22;
	static inline var MODE_SHIFT = 31;
	static inline var MODE_MASK_BIT = 0x80000000;

	public static inline function packAddress(sheetIndex:Int, spriteIndex:Int):SpriteId {
		return new SpriteId(((sheetIndex & SHEET_MASK) << SHEET_SHIFT) | (spriteIndex & SPRITE_MASK));
	}

	public inline function withPalette(colorIndex:Int):SpriteId {
		var cleared = (this : Int) & ~(MODE_MASK_BIT | (COLOR_MASK << COLOR_SHIFT));
		return new SpriteId(cleared | MODE_MASK_BIT | ((colorIndex & COLOR_MASK) << COLOR_SHIFT));
	}

	public inline function withRgba():SpriteId {
		var cleared = (this : Int) & ~(MODE_MASK_BIT | (COLOR_MASK << COLOR_SHIFT));
		return new SpriteId(cleared);
	}

	public inline function isPalette():Bool return ((this : Int) & MODE_MASK_BIT) != 0;
	public inline function getColorIndex():Int return ((this : Int) >>> COLOR_SHIFT) & COLOR_MASK;
	public inline function getSheetIndex():Int return ((this : Int) >>> SHEET_SHIFT) & SHEET_MASK;
	public inline function getSpriteIndex():Int return (this : Int) & SPRITE_MASK;

	public static inline final NONE:SpriteId = new SpriteId(-1);
	public inline function isNone():Bool return (this : Int) == -1;
}
```

- [ ] **Step 2: Update SpriteRegistry.defineSprite to use packAddress**

In `src/engine/gfx/SpriteRegistry.hx`, replace `SpriteId.pack(idx, spriteIdx)` with `SpriteId.packAddress(idx, spriteIdx)`. Same line, new constructor name. The rest of the registry is layout-agnostic (it only stores ids by name).

- [ ] **Step 3: Sanity-compile**

Run: `haxe build.hxml`
Expected: clean build. The smoke trace in `Game.init` still works because address-only ids decompose the same way for `lookup`.

- [ ] **Step 4: Commit**

```bash
git add src/engine/gfx/SpriteId.hx src/engine/gfx/SpriteRegistry.hx
git commit -m "feat(gfx): SpriteId v2 — mode bit, palette index, narrower sheet field"
```

---

### Task 2: PaletteRegistry

**Files:**
- Create: `src/engine/gfx/PaletteRegistry.hx`
- Modify: `src/engine/gfx/SpriteRegistry.hx`

Stores up to 512 named palettes. Each palette is a single packed `Int` in the existing `Color.get(a,b,c,d)` format — the same value the legacy `Screen.render` accepts as its `colors` parameter. Reusing the existing format means `Screen.renderSprite` can call straight into the same palette-blit code path.

- [ ] **Step 1: Create PaletteRegistry**

```haxe
package engine.gfx;

class PaletteRegistry {
	public var entries:Array<Int> = [];
	var indexByName:Map<String, Int> = new Map();

	public function new() {}

	public function define(name:String, colors:Int):Int {
		var existing = indexByName.get(name);
		if (existing != null) {
			entries[existing] = colors;
			return existing;
		}
		if (entries.length >= 512) throw 'PaletteRegistry full (512 entries max): cannot add $name';
		var idx = entries.length;
		entries.push(colors);
		indexByName.set(name, idx);
		return idx;
	}

	public inline function indexOf(name:String):Int {
		var i = indexByName.get(name);
		if (i == null) throw 'Unknown palette: $name';
		return i;
	}

	public inline function get(index:Int):Int return entries[index];
	public inline function count():Int return entries.length;
}
```

- [ ] **Step 2: Hang PaletteRegistry off SpriteRegistry**

In `src/engine/gfx/SpriteRegistry.hx`, after the `compositeByName` field add:

```haxe
public var palettes:PaletteRegistry = new PaletteRegistry();
```

And add a convenience method just before `lookup`:

```haxe
public inline function definePalette(name:String, colors:Int):Int {
	return palettes.define(name, colors);
}
```

- [ ] **Step 3: Compile**

Run: `haxe build.hxml`
Expected: clean.

- [ ] **Step 4: Commit**

```bash
git add src/engine/gfx/PaletteRegistry.hx src/engine/gfx/SpriteRegistry.hx
git commit -m "feat(gfx): PaletteRegistry — named palettes attached to SpriteRegistry"
```

---

### Task 3: AtlasLoader manifest extensions

**Files:**
- Modify: `src/engine/gfx/AtlasLoader.hx`
- Modify: `res/atlases/test.json`

Manifest gains an optional top-level `palettes` block and optional per-sprite `color` (palette name) or `rgba: true` flags. If a sprite specifies `color`, the loader bakes the palette index into the returned `SpriteId` via `withPalette`. If neither is specified, the id stays in default RGBA mode (the caller can tint at draw site via `withPalette`).

Palette values in JSON are arrays of 4 ints. Each int is a `Color.channel`-style value (0..555 with each digit 0..5; or -1 for transparent). The loader passes them through `Color.get(a,b,c,d)` to produce the packed `colors` int that `Screen.render` already understands.

- [ ] **Step 1: Update AtlasLoader.loadManifest to parse palettes and sprite-level color**

Replace the body of `loadManifest` in `src/engine/gfx/AtlasLoader.hx` with:

```haxe
public static function loadManifest(jsonPath:String, registry:SpriteRegistry):Void {
	var raw = hxd.Res.load(jsonPath).toText();
	var data:Dynamic = Json.parse(raw);

	var atlasesData:Array<Dynamic> = data.atlases;
	for (ad in atlasesData) {
		var img = hxd.Res.load(ad.image).toImage().getPixels();
		var sheet = new SpriteSheet(img);
		var atlas = new SpriteAtlas(ad.name, sheet);
		var sheetsData:Array<Dynamic> = ad.sheets;
		for (sd in sheetsData) {
			atlas.addSheet(new AtlasSheet(
				sd.name, atlas, sd.x, sd.y,
				sd.spriteW, sd.spriteH, sd.cols, sd.rows
			));
		}
		registry.registerAtlas(atlas);
	}

	if (data.palettes != null) {
		var pals:Dynamic = data.palettes;
		for (name in Reflect.fields(pals)) {
			var arr:Array<Int> = Reflect.field(pals, name);
			var packed = Color.get(arr[0], arr[1], arr[2], arr[3]);
			registry.definePalette(name, packed);
		}
	}

	var spritesData:Dynamic = data.sprites;
	if (spritesData != null) {
		for (name in Reflect.fields(spritesData)) {
			var entry:Dynamic = Reflect.field(spritesData, name);
			if (entry.frames != null) {
				var frames:Array<Array<Int>> = entry.frames;
				var ids = registry.defineAnim(name, entry.sheet,
					[for (f in frames) {c: f[0], r: f[1]}]);
				if (entry.color != null) {
					var palIdx = registry.palettes.indexOf(entry.color);
					for (i in 0...ids.length) {
						var key = '$name#$i';
						registry.rebindSprite(key, ids[i].withPalette(palIdx));
					}
				}
			} else {
				var id = registry.defineSprite(name, entry.sheet, entry.col, entry.row);
				if (entry.color != null) {
					var palIdx = registry.palettes.indexOf(entry.color);
					registry.rebindSprite(name, id.withPalette(palIdx));
				}
			}
		}
	}

	if (data.composites != null) {
		var comps:Dynamic = data.composites;
		for (name in Reflect.fields(comps)) {
			var c:Dynamic = Reflect.field(comps, name);
			var partsData:Array<Dynamic> = c.parts;
			var parts = [for (p in partsData)
				new CompositePart(registry.get(p.sprite), p.dx, p.dy, p.flip != null ? p.flip : 0)];
			registry.defineComposite(name, new CompositeSprite(
				name, c.w, c.h,
				c.anchorX != null ? c.anchorX : 0,
				c.anchorY != null ? c.anchorY : 0,
				parts
			));
		}
	}
}
```

Add at the top of the file:

```haxe
import engine.gfx.Color;
```

- [ ] **Step 2: Add SpriteRegistry.rebindSprite helper**

In `src/engine/gfx/SpriteRegistry.hx` add (next to `defineSprite`):

```haxe
public inline function rebindSprite(name:String, id:SpriteId):Void {
	byName.set(name, id);
}
```

This is the supported way for the loader to overwrite an address-only id with a palette-baked id without re-deriving sheet/col/row.

- [ ] **Step 3: Update test.json with a palette and color binding**

Replace `res/atlases/test.json` with:

```json
{
  "atlases": [
    {
      "name": "test",
      "image": "atlases/test.png",
      "sheets": [
        { "name": "test_8", "x": 0, "y": 0, "spriteW": 8, "spriteH": 8, "cols": 16, "rows": 16 }
      ]
    }
  ],
  "palettes": {
    "PAL_TEST": [555, 333, 111, -1]
  },
  "sprites": {
    "TEST_TILE_A": { "sheet": "test_8", "col": 0, "row": 0, "color": "PAL_TEST" },
    "TEST_TILE_B": { "sheet": "test_8", "col": 1, "row": 0 },
    "TEST_HERO_WALK_N": {
      "sheet": "test_8",
      "frames": [[0,2],[1,2],[2,2],[3,2]]
    }
  }
}
```

- [ ] **Step 4: Compile**

Run: `haxe build.hxml`
Expected: clean.

- [ ] **Step 5: Commit**

```bash
git add src/engine/gfx/AtlasLoader.hx src/engine/gfx/SpriteRegistry.hx res/atlases/test.json
git commit -m "feat(gfx): manifest palettes + per-sprite color binding"
```

---

### Task 4: Screen.renderSprite

**Files:**
- Modify: `src/engine/gfx/Screen.hx`

`renderSprite(x, y, id, flip)` is a parallel render entry point. It decodes the id, finds the source sheet pixels, and reuses the *exact* per-pixel logic from the legacy `Screen.render` (palette path for grayscale source pixels via `colors:Int`; RGBA passthrough with optional alpha blend otherwise). The only difference from the legacy method is the addressing — pixel composition is identical.

`flip` is a bitmask reusing the existing `BIT_MIRROR_X` / `BIT_MIRROR_Y` constants. The GPU path is intentionally not wired up here — `renderSprite` only uses the CPU `pixels[]` path. Wiring atlas ids through `GpuRenderer` is a follow-up beyond Plan A.

- [ ] **Step 1: Add registry reference field**

In `src/engine/gfx/Screen.hx`, after the `gpu:GpuRenderer` field add:

```haxe
public var spriteRegistry:SpriteRegistry;
```

- [ ] **Step 2: Add renderSprite method**

Add this method to `Screen`, after the existing `render` method:

```haxe
public function renderSprite(xp:Int, yp:Int, id:SpriteId, flip:Int = 0):Void {
	if (id.isNone() || spriteRegistry == null) return;

	var info = spriteRegistry.lookup(id);
	var atlasSheet = info.sheet;
	var src = atlasSheet.atlas.sheet;
	var sw = atlasSheet.spriteW;
	var sh = atlasSheet.spriteH;
	var srcOriginX = atlasSheet.pixelOffsetX + info.col * sw;
	var srcOriginY = atlasSheet.pixelOffsetY + info.row * sh;

	var colors:Int = 0;
	if (id.isPalette()) {
		colors = spriteRegistry.palettes.get(id.getColorIndex());
	}

	xp -= xOffset;
	yp -= yOffset;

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

			if (id.isPalette() && src.grayscaleMask[srcIdx]) {
				var palIdx = (colors >> (src.pixels[srcIdx] * 8)) & 255;
				if (palIdx < 255) {
					pixels[dx + dy * w] = Screen.palette[palIdx];
				}
				continue;
			}

			var dst = dx + dy * w;
			if (alpha == 255) {
				pixels[dst] = rgba;
			} else {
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
		}
	}
}
```

- [ ] **Step 3: Compile**

Run: `haxe build.hxml`
Expected: clean.

- [ ] **Step 4: Commit**

```bash
git add src/engine/gfx/Screen.hx
git commit -m "feat(gfx): Screen.renderSprite — atlas-driven render path (CPU)"
```

---

### Task 5: Smoke test in Game.init

**Files:**
- Modify: `src/game/Game.hx`

Wire the registry into the `Screen` and add a once-per-render call that draws `TEST_TILE_A` (palette-baked from manifest) at a known on-screen location. This is purely a temporary visual probe — leave a comment saying so.

- [ ] **Step 1: Find the screen field and the per-frame render hook**

Skim `src/game/Game.hx` for `screen` (the `Screen` instance) and the per-frame draw method (likely `render(g:h2d.Graphics)` or `render()`; check for the place that already calls `screen.render(...)`). The smoke draw goes there, before menus are drawn so it sits behind UI but on top of the level — a comment marks it as throwaway.

- [ ] **Step 2: Wire registry into screen**

After the existing atlas-smoke block in `Game.init`:

```haxe
var registry = new SpriteRegistry();
AtlasLoader.loadManifest("atlases/test.json", registry);
// existing trace stays
```

add:

```haxe
screen.spriteRegistry = registry;
this.spriteRegistry = registry;
```

and add a field on `Game`:

```haxe
public var spriteRegistry:SpriteRegistry;
```

- [ ] **Step 3: Add a smoke draw call in the frame render path**

In the per-frame render method, after the level/entity draw and before menu draw, add:

```haxe
// SMOKE: atlas render path — remove once a real consumer migrates.
if (spriteRegistry != null) {
	screen.renderSprite(4, 4, spriteRegistry.get("TEST_TILE_A"));
}
```

- [ ] **Step 4: Build and run**

Run: `haxe build.hxml && ./haxecraft.hl`
Expected: game launches; an 8×8 test sprite appears at the top-left of the play area, recolored according to `PAL_TEST` (white/grey/dark-grey/transparent for the four gray levels in the placeholder PNG). If nothing appears, the manifest binding or the sheet origin is off — debug before moving on.

- [ ] **Step 5: Commit**

```bash
git add src/game/Game.hx
git commit -m "feat(game): smoke-render TEST_TILE_A via atlas path"
```

---

### Task 6: Plan-level compile + sanity

- [ ] **Step 1: Final clean build**

Run: `haxe build.hxml`
Expected: zero warnings beyond pre-existing.

- [ ] **Step 2: Confirm legacy still works**

Run: `./haxecraft.hl`
Expected: title menu + gameplay render unchanged from before this branch's foundation work. The smoke sprite is the only visible new pixel.

- [ ] **Step 3: Update HoMM3 plan doc if it references the atlas system**

Search: `grep -n "SpriteId\|atlas" docs/haxecraft_homm3_plan.docx` — skip if binary; otherwise note the v2 layout change.

---

## Out of Scope (deferred to Plan B)

- Migrating real game sprites (HUD, tiles, entities, composites) to the atlas path.
- Wiring `SpriteId` through `GpuRenderer` (currently the GPU branch in legacy `Screen.render` is bypassed in `renderSprite`).
- Removing legacy `Screen.render` or magic-number tile constants.
- Real palette catalog (`PAL_GRASS_SUMMER`, `PAL_HEART`, etc.) — Plan B will populate per slice.
