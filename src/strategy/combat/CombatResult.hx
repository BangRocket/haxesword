package strategy.combat;

import strategy.army.Army;

class CombatResult {
	public var winner:Side;
	public var attackerSurvivors:Army;
	public var defenderSurvivors:Army;
	public var attackerXp:Int;
	public var defenderXp:Int;
	public var fled:Null<Side>;
	public var surrendered:Null<Side>;

	public function new(winner:Side, attackerSurvivors:Army, defenderSurvivors:Army,
	                    attackerXp:Int = 0, defenderXp:Int = 0,
	                    ?fled:Null<Side>, ?surrendered:Null<Side>) {
		this.winner = winner;
		this.attackerSurvivors = attackerSurvivors;
		this.defenderSurvivors = defenderSurvivors;
		this.attackerXp = attackerXp;
		this.defenderXp = defenderXp;
		this.fled = fled;
		this.surrendered = surrendered;
	}
}
