package game.exploration;

import game.combat.Army;
import game.combat.Doctrine;
import game.exploration.Pathfinder.PathStep;
import game.level.tile.TerrainSprites;

/**
 * A hero entity walking the adventure map. Stats + animation state live
 * here; the on-map render is handled by game.render.MapObjectRenderer.
 */
class Hero extends MapObject {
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

	// Tactical-combat archetype: passive per-category atk/def modifiers.
	// Null means "no doctrine" (everything baseline).
	public var doctrine:Doctrine = null;

	// Animation state. Cosmetic interpolation is driven by
	// HeroMovementController; rendering reads pixelX()/pixelY().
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
	public inline function pixelX():Float return (animFromX + (x - animFromX) * animProgress) * TerrainSprites.tileW + TerrainSprites.partW / 2;
	public inline function pixelY():Float return (animFromY + (y - animFromY) * animProgress) * TerrainSprites.tileH + TerrainSprites.partH / 2;
}
