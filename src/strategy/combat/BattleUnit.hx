package strategy.combat;

import strategy.army.Creature;

class BattleUnit {
	public var id:Int;
	public var creature:Creature;
	public var side:Side;
	public var count:Int;
	public var topHp:Int;
	public var x:Int;
	public var y:Int;
	public var facing:Int;             // 0 = right, 1 = left
	public var retaliationsLeft:Int;
	public var hasActedThisRound:Bool;
	public var defending:Bool;
	public var waited:Bool;
	public var shotsLeft:Int;

	public function new(id:Int, creature:Creature, side:Side, count:Int, x:Int, y:Int, facing:Int) {
		this.id = id;
		this.creature = creature;
		this.side = side;
		this.count = count;
		this.topHp = creature.hp;
		this.x = x;
		this.y = y;
		this.facing = facing;
		this.retaliationsLeft = 1;
		this.hasActedThisRound = false;
		this.defending = false;
		this.waited = false;
		this.shotsLeft = creature.shotsPerBattle;
	}

	public inline function isAlive():Bool return count > 0;
	public inline function isLarge():Bool return creature.isLarge;
	public inline function tailX():Int return isLarge() ? (facing == 0 ? x - 1 : x + 1) : x;
	public inline function tailY():Int return y;

	public function occupies(cx:Int, cy:Int):Bool {
		if (cx == x && cy == y) return true;
		if (isLarge() && cx == tailX() && cy == tailY()) return true;
		return false;
	}
}
