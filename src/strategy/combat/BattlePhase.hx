package strategy.combat;

enum BattlePhase {
	Deploying;
	AwaitingAction(unit:BattleUnit);
	ResolvingAction(action:BattleAction);
	Resolved(winner:Side);
}
