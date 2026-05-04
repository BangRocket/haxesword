package strategy.combat;

class BattleObstacle {
	public var x:Int;
	public var y:Int;
	public var blocksMovement:Bool;
	public var blocksLineOfSight:Bool;

	public function new(x:Int, y:Int, blocksMove:Bool = true, blocksLoS:Bool = false) {
		this.x = x;
		this.y = y;
		this.blocksMovement = blocksMove;
		this.blocksLineOfSight = blocksLoS;
	}
}
