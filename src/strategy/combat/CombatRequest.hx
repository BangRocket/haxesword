package strategy.combat;

import strategy.army.Army;
import strategy.world.MapTile.TerrainType;

class CombatRequest {
	public var attacker:Army;
	public var defender:Army;
	public var terrain:TerrainType;
	public var canFlee:Bool;
	public var canSurrender:Bool;

	public function new(attacker:Army, defender:Army, terrain:TerrainType,
	                    canFlee:Bool = false, canSurrender:Bool = false) {
		this.attacker = attacker;
		this.defender = defender;
		this.terrain = terrain;
		this.canFlee = canFlee;
		this.canSurrender = canSurrender;
	}
}
