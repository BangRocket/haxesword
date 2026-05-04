package strategy.core;

import strategy.world.World;

class GameState {
	public var world:World;
	public var players:Array<Player>;
	public var turnController:TurnController;

	public function new(world:World, players:Array<Player>, humanPlayerId:Int) {
		this.world = world;
		this.players = players;
		this.turnController = new TurnController(players, humanPlayerId);
	}

	public inline function calendar():Calendar return turnController.calendar;
	public inline function currentPlayer():Player return turnController.currentPlayer();
}
