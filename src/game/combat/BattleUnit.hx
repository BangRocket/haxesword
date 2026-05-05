package game.combat;

import game.combat.Creature;

class BattleUnit {
	public var id:Int;
	public var creature:Creature;
	public var unitType:TacticalUnitType;
	public var side:Side;
	public var count:Int;
	public var topHp:Int;
	public var internalHp:Int;
	public var ammo:Int;
	public var provisions:Int;
	public var x:Int;
	public var y:Int;
	public var facing:Int;             // 0 = right, 1 = left
	public var hasActedThisRound:Bool;
	public var defending:Bool;
	public var waited:Bool;

	public function new(id:Int, creature:Creature, side:Side, count:Int, x:Int, y:Int, facing:Int) {
		this.id = id;
		this.creature = creature;
		this.unitType = TacticalUnitMapping.fromCreature(creature);
		this.side = side;
		this.count = count > 0 ? 1 : 0;
		this.internalHp = count > 0 ? 100 : 0;
		this.topHp = this.internalHp;
		var def = TacticalUnitDefs.get(unitType);
		this.ammo = def.maxAmmo;
		this.provisions = def.maxProvisions;
		this.x = x;
		this.y = y;
		this.facing = facing;
		this.hasActedThisRound = false;
		this.defending = false;
		this.waited = false;
	}

	public inline function isAlive():Bool return internalHp > 0;
	public inline function isLarge():Bool return false;
	public inline function visualHp():Int return TacticalDamageModel.visualHp(internalHp);
	public inline function tacticalName():String return TacticalUnitDefs.get(unitType).name;
	public inline function tailX():Int return isLarge() ? (facing == 0 ? x - 1 : x + 1) : x;
	public inline function tailY():Int return y;

	public function applyHpDamage(damage:Int):Void {
		internalHp -= damage;
		if (internalHp < 0) internalHp = 0;
		if (internalHp > 100) internalHp = 100;
		topHp = internalHp;
		count = isAlive() ? 1 : 0;
	}

	public function occupies(cx:Int, cy:Int):Bool {
		if (cx == x && cy == y) return true;
		if (isLarge() && cx == tailX() && cy == tailY()) return true;
		return false;
	}
}
