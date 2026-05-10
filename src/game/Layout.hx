package game;

/**
 * Virtual-screen layout constants. The play area (where the world or
 * battle grid is drawn) is preserved at the original 320×240; the
 * surrounding chrome holds the HUD panels.
 *
 *      0   64               384  480
 *      +---+----------------+---+   0
 *      |   TOP RESOURCE BAR |   |
 *      +---+----------------+---+  16
 *      | L |                | R |
 *      | E |   PLAY AREA    | I |
 *      | F |    320 x 240   | G |
 *      | T |                | H |
 *      |   |                | T |
 *      +---+----------------+---+ 256
 *      |       BOTTOM STRIP     |
 *      +------------------------+ 272
 */
class Layout {
	public static inline var SCREEN_W = 480;
	public static inline var SCREEN_H = 320;

	public static inline var PLAY_X = 64;
	public static inline var PLAY_Y = 32;
	public static inline var PLAY_W = 320;
	public static inline var PLAY_H = 256;

	// Top/bottom strips bumped to 32 so the 16×16 menu frame fits — two
	// corners stack to the strip's full height with no fill row between.
	public static inline var TOP_BAR_H    = 32;
	public static inline var LEFT_PANEL_W = 64;
	public static inline var RIGHT_PANEL_W = 96;
	public static inline var BOT_BAR_H    = 32;

	// Right-panel sub-regions, all anchored at PLAY_X + PLAY_W.
	public static inline var RIGHT_X = PLAY_X + PLAY_W;
	public static inline var DAY_PANEL_Y = PLAY_Y;
	public static inline var DAY_PANEL_H = 32;
	public static inline var TURN_BTN_Y  = PLAY_Y + 32;
	public static inline var TURN_BTN_H  = 16;
	public static inline var MINIMAP_Y   = PLAY_Y + 56;
	public static inline var MINIMAP_W   = 88;
	public static inline var MINIMAP_H   = 88;
	public static inline var ACTIONS_Y   = PLAY_Y + 56 + MINIMAP_H + 8;
}
