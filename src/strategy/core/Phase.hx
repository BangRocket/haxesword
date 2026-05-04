package strategy.core;

// Combat(req) variant lands when Phase 10 introduces CombatRequest.
enum Phase {
	PlayerTurn(playerId:Int);
	NewDay;
}
