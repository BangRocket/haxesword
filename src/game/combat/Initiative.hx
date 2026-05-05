package game.combat;

class Initiative {
	public var queue:Array<BattleUnit>;
	public var roundNumber:Int;

	public function new(units:Array<BattleUnit>) {
		roundNumber = 1;
		queue = sortQueue(units.copy());
	}

	public inline function isEmpty():Bool return queue.length == 0;
	public inline function current():BattleUnit return queue[0];

	public function advance():Void {
		if (queue.length > 0) queue.shift();
		queue = queue.filter(u -> u.isAlive());
	}

	public function startRound(allUnits:Array<BattleUnit>):Void {
		for (u in allUnits) {
			u.hasActedThisRound = false;
			u.waited = false;
			u.defending = false;
		}
		queue = sortQueue(allUnits.filter(u -> u.isAlive()));
		roundNumber++;
	}

	public function moveCurrentToEnd():Void {
		if (queue.length > 0) {
			var u = queue.shift();
			u.waited = true;
			queue.push(u);
		}
	}

	static function sortQueue(units:Array<BattleUnit>):Array<BattleUnit> {
		units.sort((a, b) -> {
			var aMove = TacticalUnitDefs.get(a.unitType).move;
			var bMove = TacticalUnitDefs.get(b.unitType).move;
			if (aMove != bMove) return bMove - aMove;
			if (a.side != b.side) return a.side == Attacker ? -1 : 1;
			return a.id - b.id;
		});
		return units;
	}
}
