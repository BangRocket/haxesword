package game.campaign;

enum VictoryCondition {
	Rout;
	CaptureHQ;
	TurnLimitSurvive(turns:Int);
}
