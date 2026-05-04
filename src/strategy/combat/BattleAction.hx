package strategy.combat;

enum BattleAction {
	Move(unit:BattleUnit, path:Array<Cell>);
	MoveAndAttack(unit:BattleUnit, path:Array<Cell>, target:BattleUnit);
	Shoot(attacker:BattleUnit, target:BattleUnit);
	Wait(unit:BattleUnit);
	Defend(unit:BattleUnit);
}
