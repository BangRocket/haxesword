package strategy.combat;

import strategy.army.Army;
import strategy.world.Hero;
import strategy.world.MapTile.TerrainType;

class CombatRequest {
	public var attacker:Army;
	public var defender:Army;
	public var attackerHero:Hero;
	public var defenderHero:Hero;
	public var terrain:TerrainType;
	public var canFlee:Bool;
	public var canSurrender:Bool;

	public function new(attacker:Army, defender:Army, terrain:TerrainType,
	                    ?attackerHero:Hero, ?defenderHero:Hero,
	                    canFlee:Bool = false, canSurrender:Bool = false) {
		this.attacker = attacker;
		this.defender = defender;
		this.attackerHero = attackerHero;
		this.defenderHero = defenderHero;
		this.terrain = terrain;
		this.canFlee = canFlee;
		this.canSurrender = canSurrender;
	}
}
