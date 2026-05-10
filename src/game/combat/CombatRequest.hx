package game.combat;

import game.combat.Army;
import game.exploration.MapTile.TerrainType;

class CombatRequest {
	public var attacker:Army;
	public var defender:Army;
	public var terrain:TerrainType;
	public var canFlee:Bool;
	public var canSurrender:Bool;
	public var fogOfWar:Bool;

	public function new(attacker:Army, defender:Army, terrain:TerrainType,
	                    canFlee:Bool = false, canSurrender:Bool = false,
	                    fogOfWar:Bool = false) {
		this.attacker = attacker;
		this.defender = defender;
		this.terrain = terrain;
		this.canFlee = canFlee;
		this.canSurrender = canSurrender;
		this.fogOfWar = fogOfWar;
	}
}
