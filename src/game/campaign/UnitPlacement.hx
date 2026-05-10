package game.campaign;

import game.combat.TacticalUnitType;

class UnitPlacement {
	public var unitType:TacticalUnitType;
	public var x:Int;
	public var y:Int;
	public var hp:Int;          // Phase 1.5+; 1-100
	public var ammo:Int;        // Phase 1.5+; -1 = use unit-def default
	public var provisions:Int;  // Phase 1.5+; -1 = use unit-def default
	public var count:Int;       // Phase 1: stack size for legacy deployment

	public function new(unitType:TacticalUnitType, x:Int, y:Int,
	                    hp:Int = 100, ammo:Int = -1, provisions:Int = -1,
	                    count:Int = 10) {
		this.unitType = unitType;
		this.x = x;
		this.y = y;
		this.hp = hp;
		this.ammo = ammo;
		this.provisions = provisions;
		this.count = count;
	}
}
