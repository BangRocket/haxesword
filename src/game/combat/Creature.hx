package game.combat;

/**
 * Strategic-layer creature definition. The tactical model reads
 * unit stats from `TacticalUnitDefs` (keyed by `TacticalUnitType` via
 * `TacticalUnitMapping`); these fields are kept only for the strategic
 * layer's purposes — display, XP scoring, and large-unit deployment.
 */
class Creature {
	public var id:Int;
	public var name:String;
	public var hp:Int;          // XP scoring weight on kill
	public var isLarge:Bool;    // 2-tile footprint (vestigial today; battle still treats as 1-tile)
	public var tier:Int;        // XP scoring multiplier

	public function new(id:Int, name:String, hp:Int, isLarge:Bool = false, tier:Int = 1) {
		this.id = id;
		this.name = name;
		this.hp = hp;
		this.isLarge = isLarge;
		this.tier = tier;
	}
}
