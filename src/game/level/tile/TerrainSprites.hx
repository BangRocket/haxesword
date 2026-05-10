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

	// Resolved sprite ids per kind. The 9 slots are TL / T / TR / L / C / R / BL / B / BR.
	static var grass:Array<SpriteId>;
	static var cliff:Array<SpriteId>;
	static var waterDeep:SpriteId;
	static var bridge:SpriteId;
	static var bush:SpriteId;

	public static function init(registry:SpriteRegistry):Void {
		grass = [
			registry.get("TS_GRASS_TL"), registry.get("TS_GRASS_T"),  registry.get("TS_GRASS_TR"),
			registry.get("TS_GRASS_L"),  registry.get("TS_GRASS_C"),  registry.get("TS_GRASS_R"),
			registry.get("TS_GRASS_BL"), registry.get("TS_GRASS_B"),  registry.get("TS_GRASS_BR"),
		];
		// Cliff is a vertical strip — only top/middle/bottom variants matter for now.
		var cliffT = registry.get("TS_CLIFF_T");
		var cliffM = registry.get("TS_CLIFF_M");
		var cliffB = registry.get("TS_CLIFF_B");
		cliff = [
			cliffT, cliffT, cliffT,
			cliffM, cliffM, cliffM,
			cliffB, cliffB, cliffB,
		];
		waterDeep = registry.get("TS_WATER_DEEP");
		bridge    = registry.get("TS_BRIDGE_H");
		bush      = registry.get("TS_BUSH");
	}

	/** Render a single 64x64 terrain cell at the given grid coordinates. */
	public static function renderCell(screen:Screen, cellX:Int, cellY:Int,
	                                  kind:TerrainKind, neighborMask:Int):Void {
		var pxX = cellX * tileW;
		var pxY = cellY * tileH;
		var id = switch (kind) {
			case Grass:     grass[sliceSlot(neighborMask)];
			case Cliff:     cliff[sliceSlot(neighborMask)];
			case WaterDeep: waterDeep;
			case Bridge:    bridge;
			case Bush:      bush;
		};
		screen.renderSprite(pxX, pxY, id);
	}

	/** Render a single 64x64 terrain cell at exact pixel coordinates. */
	public static function renderCellAt(screen:Screen, pxX:Int, pxY:Int,
	                                    kind:TerrainKind, neighborMask:Int):Void {
		var id = switch (kind) {
			case Grass:     grass[sliceSlot(neighborMask)];
			case Cliff:     cliff[sliceSlot(neighborMask)];
			case WaterDeep: waterDeep;
			case Bridge:    bridge;
			case Bush:      bush;
		};
		screen.renderSprite(pxX, pxY, id);
	}

	/**
	 * 16-combination → 9-slot selection. The mask convention is "1 means the
	 * neighbor IS the same kind"; we look at which faces are EDGES (different
	 * kind) to pick the slice with matching transparent edges.
	 */
	static inline function sliceSlot(mask:Int):Int {
		var n = (mask & 1) == 0;   // north is different
		var e = (mask & 2) == 0;   // east is different
		var s = (mask & 4) == 0;   // south is different
		var w = (mask & 8) == 0;   // west is different
		// Corners: two adjacent edges different.
		if (n && w) return 0;       // TL
		if (n && e) return 2;       // TR
		if (s && w) return 6;       // BL
		if (s && e) return 8;       // BR
		// Edges: one edge different.
		if (n) return 1;            // T
		if (s) return 7;            // B
		if (w) return 3;            // L
		if (e) return 5;            // R
		// All neighbors match → center fill.
		return 4;
	}
}
