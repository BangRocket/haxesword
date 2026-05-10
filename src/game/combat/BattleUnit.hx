package game.combat;

import game.combat.Creature;

/**
 * In-battle representation of one stack/unit. The AW tactical model is
 * single-entity: each instance is a 100-internal-HP unit regardless of
 * the strategic-layer stack size that produced it. Strategic-layer
 * count survives in `creature` (for display) and the buildResult path,
 * not on the battle unit itself.
 */
class BattleUnit {
	public var id:Int;
	public var creature:Creature;
	public var unitType:TacticalUnitType;
	public var side:Side;
	public var internalHp:Int;
	public var ammo:Int;
	public var x:Int;
	public var y:Int;
	public var facing:Int;       // 0 = right, 1 = left
	public var defending:Bool;
	public var originalCount:Int;  // strategic-layer stack size; survivors scale by HP%

	public function new(id:Int, creature:Creature, side:Side, count:Int, x:Int, y:Int, facing:Int) {
		this.id = id;
		this.creature = creature;
		this.unitType = TacticalUnitMapping.fromCreature(creature);
		this.side = side;
		this.internalHp = 100;
		this.originalCount = count > 0 ? count : 1;
		var def = TacticalUnitDefs.get(unitType);
		this.ammo = def.maxAmmo;
		this.x = x;
		this.y = y;
		this.facing = facing;
		this.defending = false;
	}

	/**
	 * Strategic-layer survivor count after a battle, scaled by remaining HP.
	 * A stack of 8 ending at 30/100 HP returns 3 (ceil), preserving the
	 * "wounded stack" semantics that pure-AW atomicity would erase.
	 */
	public inline function survivorCount():Int {
		if (internalHp <= 0) return 0;
		var n = Std.int(Math.ceil(originalCount * internalHp / 100.0));
		return n < 1 ? 1 : n;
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
	}

	public function occupies(cx:Int, cy:Int):Bool {
		if (cx == x && cy == y) return true;
		if (isLarge() && cx == tailX() && cy == tailY()) return true;
		return false;
	}
}
