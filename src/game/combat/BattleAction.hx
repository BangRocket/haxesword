package game.combat;

enum BattleAction {
	Move(unit:BattleUnit, path:Array<Cell>);
	MoveAndAttack(unit:BattleUnit, path:Array<Cell>, target:BattleUnit);
	MoveAndDefend(unit:BattleUnit, path:Array<Cell>);
	Shoot(attacker:BattleUnit, target:BattleUnit);
	Wait(unit:BattleUnit);
	Defend(unit:BattleUnit);
}
