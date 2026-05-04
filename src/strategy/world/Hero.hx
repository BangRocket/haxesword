package strategy.world;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import strategy.army.Army;
import strategy.world.Pathfinder.PathStep;

/**
 * A hero entity walking the adventure map. Stats + animation state live
 * here; pathfinding (Phase 8) and per-step interaction wiring (Phase 11+)
 * arrive in later phases. For now, the hero supports cosmetic
 * interpolation between adjacent tiles and a simple greedy move toward
 * a click target.
 */
class Hero extends MapObject {
	// 16x16 hero composed from a 2x2 grid of 8x8 atlas sprites.
	public static var bodyTL:SpriteId = SpriteId.NONE;
	public static var bodyTR:SpriteId = SpriteId.NONE;
	public static var bodyBL:SpriteId = SpriteId.NONE;
	public static var bodyBR:SpriteId = SpriteId.NONE;

	public var name:String;
	public var faction:Int;
	public var level:Int = 1;
	public var experience:Int = 0;

	// Primary stats.
	public var attack:Int = 1;
	public var defense:Int = 1;
	public var spellPower:Int = 1;
	public var knowledge:Int = 1;

	// Resources.
	public var mana:Int = 10;
	public var maxMovement:Int = 1500;
	public var movementRemaining:Int = 1500;
	public var scoutingRadius:Int = 5;

	// Hero's army stacks — populated by buildDemoWorld for now; recruited
	// from towns once Phase 13 lands.
	public var army:Army = new Army();

	// Future systems — stub fields until later phases land.
	public var artifacts:Array<Int> = [];
	public var spells:Array<Int> = [];

	// Animation state.
	public var animFromX:Int;
	public var animFromY:Int;
	public var animProgress:Float = 1.0; // 1.0 = settled at (x, y)
	public var facing:Int = 0;

	// Click-to-move state. pendingPath is the preview shown after the
	// first click; on a confirming second click it copies into
	// committedPath which the movement controller consumes.
	public var pendingPath:Array<PathStep> = null;
	public var pendingTarget:Null<{map:Int, x:Int, y:Int}> = null;
	public var committedPath:Array<PathStep> = null;
	public var pathStep:Int = 0;

	public function new(name:String, x:Int, y:Int, owner:Int = 0, faction:Int = 0) {
		super(x, y);
		this.name = name;
		this.owner = owner;
		this.faction = faction;
		this.animFromX = x;
		this.animFromY = y;
	}

	/** Cosmetic pixel position; lerped between animFromX/Y and current x/y. */
	public inline function pixelX():Float return (animFromX + (x - animFromX) * animProgress) * 16 + 4;
	public inline function pixelY():Float return (animFromY + (y - animFromY) * animProgress) * 16 + 4;

	override public function render(screen:Screen, camX:Int, camY:Int):Void {
		var color = Color.get(-1, 100, 220, 532);
		// pixelX/Y currently bias by +4 (centering an 8x8 sprite in a 16px tile).
		// For a 16x16 hero we want the top-left corner of the tile, so back that out.
		var px = Std.int(pixelX()) - camX - 4;
		var py = Std.int(pixelY()) - camY - 4;
		screen.renderSpriteColored(px,     py,     bodyTL, color, 0);
		screen.renderSpriteColored(px + 8, py,     bodyTR, color, 0);
		screen.renderSpriteColored(px,     py + 8, bodyBL, color, 0);
		screen.renderSpriteColored(px + 8, py + 8, bodyBR, color, 0);
	}
}
