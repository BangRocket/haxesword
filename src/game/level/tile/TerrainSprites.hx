package game.level.tile;

import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.gfx.SpriteRegistry;

/**
 * Tiny Swords battle terrain renderer. 64x64 px cells.
 *
 * 9-slice variant selection is driven by a 4-bit cardinal-neighbor mask
 * passed by the renderer:
 *   bit 0 = north neighbor same kind
 *   bit 1 = east  neighbor same kind
 *   bit 2 = south neighbor same kind
 *   bit 3 = west  neighbor same kind
 *
 * The 16 mask combinations collapse to 9 slice positions
 * (TL T TR / L C R / BL B BR), with TL/TR/BL/BR for cells that have two
 * adjacent edges, T/B/L/R for cells with one edge, and C for fully-enclosed
 * fill cells.
 */
class TerrainSprites {
	public static inline var tileW:Int = 64;
	public static inline var tileH:Int = 64;

	// Resolved sprite ids per kind. The 9 grass slots are TL/T/TR/L/C/R/BL/B/BR.
	// Cliff is no longer a paintable kind — cliff faces are emergent from
	// elevation differences and rendered as overlays via the cliff-* sprites.
	static var grass:Array<SpriteId>;
	static var waterDeep:SpriteId;
	static var bridge:SpriteId;
	static var bush:SpriteId;

	// Cliff overlay sprites used by `BattleRenderer` to draw walls at cells
	// whose cardinal neighbors are higher elevation. Tiny Swords convention:
	// walls face south (the camera), so the bottom-row variants are the only
	// ones we use for "foot-of-cliff" placement.
	public static var cliffBM(default, null):SpriteId;
	public static var cliffBL(default, null):SpriteId;
	public static var cliffBR(default, null):SpriteId;
	public static var cliffWaterBM(default, null):SpriteId;
	public static var cliffWaterBL(default, null):SpriteId;
	public static var cliffWaterBR(default, null):SpriteId;
	public static var cliffL(default, null):SpriteId;
	public static var cliffR(default, null):SpriteId;
	public static var cliffM(default, null):SpriteId;

	public static function init(registry:SpriteRegistry):Void {
		grass = [
			registry.get("TS_GRASS_TL"), registry.get("TS_GRASS_T"),  registry.get("TS_GRASS_TR"),
			registry.get("TS_GRASS_L"),  registry.get("TS_GRASS_C"),  registry.get("TS_GRASS_R"),
			registry.get("TS_GRASS_BL"), registry.get("TS_GRASS_B"),  registry.get("TS_GRASS_BR"),
		];
		waterDeep = registry.get("TS_WATER_DEEP");
		bridge    = registry.get("TS_BRIDGE_H");
		bush      = registry.get("TS_BUSH");

		cliffBM       = registry.get("TS_CLIFF_BM");
		cliffBL       = registry.get("TS_CLIFF_BL");
		cliffBR       = registry.get("TS_CLIFF_BR");
		cliffWaterBM  = registry.get("TS_CLIFF_WATER_BM");
		cliffWaterBL  = registry.get("TS_CLIFF_WATER_BL");
		cliffWaterBR  = registry.get("TS_CLIFF_WATER_BR");
		cliffL        = registry.get("TS_CLIFF_L");
		cliffR        = registry.get("TS_CLIFF_R");
		cliffM        = registry.get("TS_CLIFF_M");
	}

	/** Render a single 64x64 terrain cell at the given grid coordinates. */
	public static function renderCell(screen:Screen, cellX:Int, cellY:Int,
	                                  kind:TerrainKind, neighborMask:Int):Void {
		renderCellAt(screen, cellX * tileW, cellY * tileH, kind, neighborMask);
	}

	/** Render a single 64x64 terrain cell at exact pixel coordinates. */
	public static function renderCellAt(screen:Screen, pxX:Int, pxY:Int,
	                                    kind:TerrainKind, neighborMask:Int):Void {
		var id = switch (kind) {
			case Grass:     grass[sliceSlot(neighborMask)];
			case Cliff:     grass[sliceSlot(neighborMask)];  // legacy; renders as grass
			case WaterDeep: waterDeep;
			case Bridge:    bridge;
			case Bush:      bush;
		};
		screen.renderSprite(pxX, pxY, id);
	}

	/**
	 * 16-combination → 9-slot selection. The mask bit set on a side means
	 * "an edge is needed there" (the neighbor in that direction is lower
	 * elevation, so the plateau has a cliff face on that side).
	 */
	public static inline function sliceSlot(mask:Int):Int {
		var n = (mask & 1) != 0;   // edge needed on top
		var e = (mask & 2) != 0;
		var s = (mask & 4) != 0;
		var w = (mask & 8) != 0;
		// Corners: two adjacent edges.
		if (n && w) return 0;       // TL
		if (n && e) return 2;       // TR
		if (s && w) return 6;       // BL
		if (s && e) return 8;       // BR
		// Edges: one edge.
		if (n) return 1;            // T
		if (s) return 7;            // B
		if (w) return 3;            // L
		if (e) return 5;            // R
		// No edges → center fill.
		return 4;
	}
}
