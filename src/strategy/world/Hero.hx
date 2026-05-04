package strategy.world;

import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;

/**
 * A hero entity walking the adventure map. Stats + animation state live
 * here; pathfinding (Phase 8) and per-step interaction wiring (Phase 11+)
 * arrive in later phases. For now, the hero supports cosmetic
 * interpolation between adjacent tiles and a simple greedy move toward
 * a click target.
 */
class Hero extends MapObject {
	public static var bodySpriteId:SpriteId = SpriteId.NONE;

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

	// Future systems — stub fields until later phases land.
	public var artifacts:Array<Int> = [];
	public var spells:Array<Int> = [];

	// Animation state.
	public var animFromX:Int;
	public var animFromY:Int;
	public var animProgress:Float = 1.0; // 1.0 = settled at (x, y)
	public var facing:Int = 0;

	// Pending click-to-move target on the current map.
	public var moveTarget:Null<{tx:Int, ty:Int}> = null;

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
		screen.renderSpriteColored(
			Std.int(pixelX()) - camX,
			Std.int(pixelY()) - camY,
			bodySpriteId, color, 0
		);
	}
}
