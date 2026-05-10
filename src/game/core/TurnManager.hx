package game.core;

import game.exploration.Hero;
import game.exploration.HeroMovementController;
import game.exploration.StrategyAI;
import game.exploration.World;

/**
 * Orchestrates the adventure-mode turn flow on top of TurnController.
 * Handles AI planning triggers, movement-completion auto-end, and phase
 * transition bookkeeping so Game.hx stays focused on input dispatch.
 */
class TurnManager {
	public var turnController:TurnController;
	public var aiTurnPlanned:Bool = false;

	var lastPhase:Phase;

	public function new(turnController:TurnController) {
		this.turnController = turnController;
		this.lastPhase = turnController.phase;
	}

	public inline function isHumanTurn():Bool {
		return switch (turnController.phase) {
			case PlayerTurn(id): id == turnController.humanPlayerId;
			case _: false;
		}
	}

	/**
	 * Call once per tick after input is polled but before hero movers tick.
	 * Handles phase-change detection, AI planning, and turn-controller tick.
	 */
	public function tick(world:World, players:Array<Player>):Void {
		var phase = turnController.phase;

		// Detect phase transitions so we can reset AI state when entering human turn.
		if (lastPhase != phase) {
			switch (phase) {
				case PlayerTurn(id) if (id == turnController.humanPlayerId):
					aiTurnPlanned = false;
				default:
			}
			lastPhase = phase;
		}

		// Phase 15: plan once at the start of an AI turn.
		switch (phase) {
			case PlayerTurn(id):
				if (!aiTurnPlanned && id != turnController.humanPlayerId) {
					var aiPlayer = findPlayer(id, players);
					if (aiPlayer != null) {
						aiPlayer.applyVision();
						for (h in aiPlayer.heroes) StrategyAI.planHero(h, aiPlayer, world);
					}
					aiTurnPlanned = true;
				}
			default:
		}

		turnController.tick();
	}

	/**
	 * Returns true when all AI heroes have stopped moving and the turn should
	 * auto-end. Call after hero movers have ticked.
	 */
	public function checkAIAutoEnd(players:Array<Player>):Bool {
		return switch (turnController.phase) {
			case PlayerTurn(id) if (id != turnController.humanPlayerId):
				var aiPlayer = findPlayer(id, players);
				if (aiPlayer != null) {
					for (h in aiPlayer.heroes) {
						if (h.committedPath != null) return false;
					}
					return aiTurnPlanned;
				}
				false;
			default:
				false;
		}
	}

	public function endTurn():Void {
		turnController.endTurn();
		aiTurnPlanned = false;
	}

	static function findPlayer(id:Int, players:Array<Player>):Player {
		for (p in players) if (p.id == id) return p;
		return null;
	}
}
