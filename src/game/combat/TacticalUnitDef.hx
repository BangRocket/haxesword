package game.combat;

class TacticalUnitDef {
	public var type:TacticalUnitType;
	public var name:String;
	public var cost:Int;
	public var move:Int;
	public var vision:Int;
	public var movementType:TacticalMovementType;
	public var maxProvisions:Int;
	public var provisionsPerDay:Int;
	public var maxAmmo:Int;
	public var minRange:Int;
	public var maxRange:Int;
	public var indirect:Bool;

	public function new(type:TacticalUnitType, name:String, cost:Int, move:Int, vision:Int,
	                    movementType:TacticalMovementType, maxProvisions:Int, provisionsPerDay:Int,
	                    maxAmmo:Int, minRange:Int, maxRange:Int, indirect:Bool = false) {
		this.type = type;
		this.name = name;
		this.cost = cost;
		this.move = move;
		this.vision = vision;
		this.movementType = movementType;
		this.maxProvisions = maxProvisions;
		this.provisionsPerDay = provisionsPerDay;
		this.maxAmmo = maxAmmo;
		this.minRange = minRange;
		this.maxRange = maxRange;
		this.indirect = indirect;
	}

	public inline function canAttack():Bool return maxRange > 0;
	public inline function canAttackAfterMove():Bool return canAttack() && !indirect;
}
