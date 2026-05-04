package strategy.world;

import strategy.army.Army;

/**
 * A town on the adventure map. Holds a list of dwelling slots, an
 * optional garrison army, and a "visiting hero" reference set when a
 * hero halts adjacent to the town tile. Rendering lives in
 * game.render.MapObjectRenderer.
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
}
