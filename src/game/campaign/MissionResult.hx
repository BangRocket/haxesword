package game.campaign;

class MissionResult {
	public var missionId:String;
	public var won:Bool;
	public var turnsTaken:Int;
	public var unitsLost:Int;

	public function new(missionId:String, won:Bool, turnsTaken:Int, unitsLost:Int) {
		this.missionId = missionId;
		this.won = won;
		this.turnsTaken = turnsTaken;
		this.unitsLost = unitsLost;
	}
}
