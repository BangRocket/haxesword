package strategy.world;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import strategy.army.Army;

/**
 * A town on the adventure map. Holds a list of dwelling slots, an
 * optional garrison army, and a "visiting hero" reference set when a
 * hero halts adjacent to the town tile.
 */
class Town extends MapObject {
	public var faction:Int;
	public var name:String;
	public var dwellings:Array<DwellingState>;
	public var garrisonArmy:Army;
	public var visitingHero:Hero;
	public var hasBuiltToday:Bool;

	public function new(x:Int, y:Int, faction:Int, name:String, owner:Int = -1) {
		super(x, y);
		this.faction = faction;
		this.name = name;
		this.owner = owner;
		this.blocksMovement = false;
		this.dwellings = [for (_ in 0...Faction.dwellings(faction).length) new DwellingState()];
		this.garrisonArmy = new Army();
		this.visitingHero = null;
		this.hasBuiltToday = false;
	}

	/** Phase 13 weekly creature growth: built dwellings refill `available`. */
	public function onWeekStart():Void {
		var defs = Faction.dwellings(faction);
		for (i in 0...dwellings.length) {
			var d = dwellings[i];
			if (d.built) d.available += defs[i].weeklyGrowth;
		}
	}

	public function onDayStart():Void {
		hasBuiltToday = false;
	}

	override public function render(screen:Screen, camX:Int, camY:Int):Void {
		var unclaimedCol = Color.get(-1, 555, 555, 444);
		var ownedCol     = Color.get(-1, 252, 252, 252);
		var enemyCol     = Color.get(-1, 511, 511, 511);
		var col = owner < 0 ? unclaimedCol : (owner == 0 ? ownedCol : enemyCol);
		var px = x * 16 - camX;
		var py = y * 16 - camY;
		Font.draw("T", screen, px + 4, py + 1, col);
		Font.draw(name.charAt(0), screen, px + 4, py + 9, col);
	}
}
