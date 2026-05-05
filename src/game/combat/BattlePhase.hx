package game.combat;

/**
 * Advance Wars-style turn flow:
 * - Deploying: initial setup.
 * - SideTurn(side): the named side's turn. The player can pick any
 *   non-spent friendly unit and act with it, in any order. Ends
 *   explicitly when the player presses end-turn (or all units are
 *   spent on the AI side).
 * - MovePreview(unit, destX, destY, target): the player has chosen
 *   a destination cell (and optionally an attack target). An action
 *   menu is open. Right-click cancels back to SideTurn.
 * - ResolvingAction(action): commit-then-animate.
 * - Resolved(winner): combat over.
 */
enum BattlePhase {
	Deploying;
	SideTurn(side:Side);
	MovePreview(unit:BattleUnit, destX:Int, destY:Int, target:BattleUnit);
	ResolvingAction(action:BattleAction);
	Resolved(winner:Side);
}
